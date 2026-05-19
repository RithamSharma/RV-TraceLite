`timescale 1ns/1ps
module tb_trace_packet_encoder;
    import rvtrace_pkg::*;
    logic clk=0, reset;
    logic retire_valid, branch_taken, retire_cause_valid;
    event_kind_t event_kind;
    logic [31:0] retire_pc, retire_next_pc, retire_cause;
    logic packet_valid, packet_ready, overflow_sticky;
    logic [PACKET_BITS-1:0] packet_data;
    logic [31:0] dropped_event_count;
    logic [PACKET_BITS-1:0] held_packet;
    int checks;

    always #5 clk = ~clk;
    trace_packet_encoder #(.RESET_PC(32'h100), .SYNC_INTERVAL(4)) dut (.*);

    task automatic check_packet(input logic [7:0] expected_type,
                                input logic [7:0] expected_flags,
                                input logic [31:0] expected_source,
                                input logic [31:0] expected_target,
                                input logic [31:0] expected_metadata);
        begin
            checks++;
            if (!packet_valid || packet_data[15:0] !== 16'h5aa5 ||
                packet_data[23:16] !== expected_type || packet_data[31:24] !== expected_flags ||
                packet_data[63:32] !== expected_source || packet_data[95:64] !== expected_target ||
                packet_data[127:96] !== expected_metadata) begin
                $display("FAIL packet valid=%b type=%h flags=%h source=%h target=%h metadata=%h",
                         packet_valid, packet_data[23:16], packet_data[31:24],
                         packet_data[63:32], packet_data[95:64], packet_data[127:96]);
                $display("EXPECTED type=%h flags=%h source=%h target=%h metadata=%h magic=5aa5 got_magic=%h",
                         expected_type, expected_flags, expected_source, expected_target,
                         expected_metadata, packet_data[15:0]);
                $fatal(1);
            end
        end
    endtask

    task automatic retire(input event_kind_t kind, input logic taken,
                          input logic [31:0] source, input logic [31:0] target);
        begin
            @(negedge clk);
            retire_valid=1; event_kind=kind; branch_taken=taken;
            retire_pc=source; retire_next_pc=target;
            @(posedge clk); #1;
            retire_valid=0;
        end
    endtask

    initial begin
        checks=0; reset=1; retire_valid=0; event_kind=EVENT_SEQUENTIAL;
        branch_taken=0; retire_pc=0; retire_next_pc=0;
        retire_cause_valid=0; retire_cause=0; packet_ready=1;
        repeat(2) @(posedge clk);
        @(negedge clk); reset=0;
        @(posedge clk); #1;
        check_packet(PACKET_SYNC, 0, 32'h100, 32'h100, 0);

        retire(EVENT_SEQUENTIAL, 0, 32'h100, 32'h104);
        if (packet_valid) $fatal(1, "sequential instruction emitted a packet");

        retire(EVENT_BRANCH, 1, 32'h104, 32'h120);
        check_packet(PACKET_BRANCH, 8'h01, 32'h104, 32'h120, 0);

        @(posedge clk); #1;
        if (packet_valid) $fatal(1, "accepted branch packet did not clear");

        @(negedge clk); packet_ready=0;
        retire(EVENT_CALL, 0, 32'h120, 32'h200);
        check_packet(PACKET_CALL, 0, 32'h120, 32'h200, 0);
        held_packet=packet_data;
        retire(EVENT_RETURN, 0, 32'h220, 32'h124);
        if (packet_data !== held_packet) $fatal(1, "packet changed during backpressure");
        if (!overflow_sticky || dropped_event_count != 1)
            $fatal(1, "lost event was not recorded");

        @(negedge clk); packet_ready=1;
        @(posedge clk); #1;
        check_packet(PACKET_OVERFLOW, 0, 32'h124, 32'h124, 1);
        @(posedge clk); #1;
        check_packet(PACKET_SYNC, 0, 32'h124, 32'h124, 0);
        @(posedge clk); #1;
        if (packet_valid) $fatal(1, "packet valid did not clear");

        retire(EVENT_SEQUENTIAL, 0, 32'h124, 32'h128);
        retire(EVENT_SEQUENTIAL, 0, 32'h128, 32'h12c);
        retire(EVENT_SEQUENTIAL, 0, 32'h12c, 32'h130);
        retire(EVENT_SEQUENTIAL, 0, 32'h130, 32'h134);
        retire(EVENT_SEQUENTIAL, 0, 32'h134, 32'h138);
        check_packet(PACKET_SYNC, 0, 32'h134, 32'h134, 0);

        @(negedge clk); packet_ready=0;
        retire(EVENT_DIRECT_JUMP, 0, 32'h138, 32'h180);
        if (!packet_valid) $fatal(1, "jump packet missing before reset");
        @(negedge clk); reset=1;
        @(posedge clk); #1;
        if (packet_valid || overflow_sticky || dropped_event_count != 0)
            $fatal(1, "reset did not clear encoder state");
        @(negedge clk); reset=0; packet_ready=1;
        @(posedge clk); #1;
        check_packet(PACKET_SYNC, 0, 32'h100, 32'h100, 0);

        $display("PASS tb_trace_packet_encoder (%0d packet checks)", checks);
        $finish;
    end
endmodule
