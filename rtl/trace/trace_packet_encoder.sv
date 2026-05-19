`timescale 1ns/1ps
module trace_packet_encoder #(
    parameter logic [31:0] RESET_PC = 32'h0000_0000,
    parameter int unsigned SYNC_INTERVAL = 256
) (
    input  logic                     clk,
    input  logic                     reset,
    input  logic                     retire_valid,
    input  rvtrace_pkg::event_kind_t event_kind,
    input  logic                     branch_taken,
    input  logic [31:0]              retire_pc,
    input  logic [31:0]              retire_next_pc,
    input  logic                     retire_cause_valid,
    input  logic [31:0]              retire_cause,
    output logic                     packet_valid,
    input  logic                     packet_ready,
    output logic [rvtrace_pkg::PACKET_BITS-1:0] packet_data,
    output logic                     overflow_sticky,
    output logic [31:0]              dropped_event_count
);
    import rvtrace_pkg::*;

    logic initial_sync_pending;
    logic recovery_sync_pending;
    logic periodic_sync_pending;
    logic overflow_pending;
    logic [31:0] sync_counter;
    logic [31:0] last_next_pc;
    logic slot_available;
    logic trace_event;

    assign slot_available = !packet_valid || packet_ready;
    assign trace_event = retire_valid && (event_kind != EVENT_SEQUENTIAL);

    function automatic packet_type_t packet_type_for_event(input event_kind_t kind);
        case (kind)
            EVENT_BRANCH: packet_type_for_event = PACKET_BRANCH;
            EVENT_DIRECT_JUMP,
            EVENT_INDIRECT_JUMP: packet_type_for_event = PACKET_JUMP;
            EVENT_CALL:   packet_type_for_event = PACKET_CALL;
            EVENT_RETURN: packet_type_for_event = PACKET_RETURN;
            EVENT_TRAP:   packet_type_for_event = PACKET_TRAP;
            default:      packet_type_for_event = PACKET_SYNC;
        endcase
    endfunction

    always_ff @(posedge clk) begin
        if (reset) begin
            packet_valid          <= 1'b0;
            packet_data           <= '0;
            initial_sync_pending  <= 1'b1;
            recovery_sync_pending <= 1'b0;
            periodic_sync_pending <= 1'b0;
            overflow_pending      <= 1'b0;
            overflow_sticky       <= 1'b0;
            dropped_event_count   <= 32'd0;
            sync_counter          <= 32'd0;
            last_next_pc          <= RESET_PC;
        end else begin
            if (retire_valid) begin
                last_next_pc <= retire_next_pc;
                if (SYNC_INTERVAL > 0) begin
                    if (sync_counter == SYNC_INTERVAL - 1) begin
                        sync_counter          <= 32'd0;
                        periodic_sync_pending <= 1'b1;
                    end else begin
                        sync_counter <= sync_counter + 1'b1;
                    end
                end
            end

            if (slot_available) begin
                packet_valid <= 1'b0;

                if (initial_sync_pending) begin
                    packet_valid         <= 1'b1;
                    packet_data          <= make_packet(PACKET_SYNC, 8'd0, RESET_PC, RESET_PC, 32'd0);
                    initial_sync_pending <= 1'b0;
                    if (trace_event) begin
                        overflow_pending    <= 1'b1;
                        overflow_sticky     <= 1'b1;
                        dropped_event_count <= dropped_event_count + 1'b1;
                    end
                end else if (overflow_pending) begin
                    packet_valid          <= 1'b1;
                    packet_data           <= make_packet(PACKET_OVERFLOW, 8'd0,
                                                         last_next_pc, last_next_pc,
                                                         dropped_event_count);
                    recovery_sync_pending <= 1'b1;
                    if (trace_event) begin
                        overflow_pending    <= 1'b1;
                        overflow_sticky     <= 1'b1;
                        dropped_event_count <= 32'd1;
                    end else begin
                        overflow_pending    <= 1'b0;
                        dropped_event_count <= 32'd0;
                    end
                end else if (recovery_sync_pending) begin
                    packet_valid          <= 1'b1;
                    packet_data           <= make_packet(PACKET_SYNC, 8'd0,
                                                         last_next_pc, last_next_pc, 32'd0);
                    recovery_sync_pending <= 1'b0;
                    periodic_sync_pending <= 1'b0;
                    if (trace_event) begin
                        overflow_pending    <= 1'b1;
                        overflow_sticky     <= 1'b1;
                        dropped_event_count <= dropped_event_count + 1'b1;
                    end
                end else if (trace_event) begin
                    packet_valid <= 1'b1;
                    packet_data  <= make_packet(
                        packet_type_for_event(event_kind),
                        {(6'd0), (event_kind == EVENT_TRAP) && retire_cause_valid,
                         (event_kind == EVENT_BRANCH) && branch_taken},
                        retire_pc,
                        retire_next_pc,
                        ((event_kind == EVENT_TRAP) && retire_cause_valid) ? retire_cause : 32'd0
                    );
                end else if (retire_valid && periodic_sync_pending) begin
                    packet_valid          <= 1'b1;
                    packet_data           <= make_packet(PACKET_SYNC, 8'd0,
                                                         retire_pc, retire_pc, 32'd0);
                    periodic_sync_pending <= 1'b0;
                end
            end else if (trace_event) begin
                overflow_pending    <= 1'b1;
                overflow_sticky     <= 1'b1;
                dropped_event_count <= dropped_event_count + 1'b1;
            end
        end
    end
endmodule
