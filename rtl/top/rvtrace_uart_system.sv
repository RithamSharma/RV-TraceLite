`timescale 1ns/1ps
module rvtrace_uart_system #(
    parameter MEM_FILE = "software/build/trace_demo.hex",
    parameter int unsigned CLOCK_FREQUENCY = 100_000_000,
    parameter int unsigned BAUD_RATE = 115_200,
    parameter int unsigned FIFO_DEPTH = 32,
    parameter int unsigned SYNC_INTERVAL = 256
) (
    input  logic        clk,
    input  logic        reset,
    output logic        uart_tx_out,
    output logic        core_trap,
    output logic        trace_overflow,
    output logic        trace_activity,
    output logic        transport_idle,
    output logic        result_valid,
    output logic [31:0] result_value,
    output logic [31:0] retired_count,
    output logic [31:0] control_flow_count,
    output logic [31:0] emitted_packet_count,
    output logic [15:0] fifo_high_watermark,
    output logic [3:0]  visualizer_leds,
    output logic        visualizer_active,
    output logic        visualizer_overflow
);
    import rvtrace_pkg::*;
    localparam int FIFO_COUNT_WIDTH = $clog2(FIFO_DEPTH + 1);

    logic retire_valid, retire_trap, retire_cause_valid, branch_taken, is_control_flow;
    logic [31:0] retire_instruction, retire_pc, retire_next_pc, retire_cause;
    event_kind_t event_kind;
    logic encoder_valid, encoder_ready;
    logic [PACKET_BITS-1:0] encoder_data;
    logic [31:0] dropped_event_count;
    logic fifo_valid, fifo_ready;
    logic [PACKET_BITS-1:0] fifo_data;
    logic [FIFO_COUNT_WIDTH-1:0] fifo_occupancy, fifo_high;
    logic fifo_overflow_attempt, fifo_underflow_attempt;
    logic byte_valid, byte_ready, uart_busy, serializer_active;
    logic [7:0] byte_data;

    rvtrace_core_system #(.MEM_FILE(MEM_FILE)) core_system (
        .clk(clk), .reset(reset), .core_trap(core_trap),
        .retire_valid(retire_valid), .retire_instruction(retire_instruction),
        .retire_pc(retire_pc), .retire_next_pc(retire_next_pc),
        .retire_trap(retire_trap), .retire_cause_valid(retire_cause_valid),
        .retire_cause(retire_cause), .event_kind(event_kind),
        .branch_taken(branch_taken), .is_control_flow(is_control_flow),
        .result_valid(result_valid), .result_value(result_value)
    );

    trace_packet_encoder #(.RESET_PC(32'd0), .SYNC_INTERVAL(SYNC_INTERVAL)) encoder (
        .clk(clk), .reset(reset), .retire_valid(retire_valid), .event_kind(event_kind),
        .branch_taken(branch_taken), .retire_pc(retire_pc), .retire_next_pc(retire_next_pc),
        .retire_cause_valid(retire_cause_valid), .retire_cause(retire_cause),
        .packet_valid(encoder_valid), .packet_ready(encoder_ready), .packet_data(encoder_data),
        .overflow_sticky(trace_overflow), .dropped_event_count(dropped_event_count)
    );

    trace_fifo #(.WIDTH(PACKET_BITS), .DEPTH(FIFO_DEPTH)) fifo (
        .clk(clk), .reset(reset), .in_valid(encoder_valid), .in_ready(encoder_ready),
        .in_data(encoder_data), .out_valid(fifo_valid), .out_ready(fifo_ready),
        .out_data(fifo_data), .occupancy(fifo_occupancy), .high_watermark(fifo_high),
        .overflow_attempt(fifo_overflow_attempt), .underflow_attempt(fifo_underflow_attempt)
    );

    packet_serializer #(.PACKET_BITS(PACKET_BITS)) serializer (
        .clk(clk), .reset(reset), .packet_valid(fifo_valid), .packet_ready(fifo_ready),
        .packet_data(fifo_data), .byte_valid(byte_valid), .byte_ready(byte_ready),
        .byte_data(byte_data), .active(serializer_active)
    );

    uart_tx #(.CLOCK_FREQUENCY(CLOCK_FREQUENCY), .BAUD_RATE(BAUD_RATE)) transmitter (
        .clk(clk), .reset(reset), .data_valid(byte_valid), .data_ready(byte_ready),
        .data(byte_data), .tx(uart_tx_out), .busy(uart_busy)
    );

    trace_event_visualizer #(
        .DEPTH(16),
        .SHOW_CYCLES(CLOCK_FREQUENCY * 3 / 10),
        .GAP_CYCLES(CLOCK_FREQUENCY / 10)
    ) event_replay (
        .clk(clk), .reset(reset), .event_valid(retire_valid), .event_kind(event_kind),
        .leds(visualizer_leds), .replay_active(visualizer_active),
        .overflow_sticky(visualizer_overflow)
    );

    assign trace_activity = encoder_valid || fifo_valid || serializer_active || uart_busy;
    assign transport_idle = !encoder_valid && !fifo_valid && !serializer_active && !uart_busy;
    assign fifo_high_watermark = {{(16-FIFO_COUNT_WIDTH){1'b0}}, fifo_high};

    always_ff @(posedge clk) begin
        if (reset) begin
            retired_count       <= 32'd0;
            control_flow_count  <= 32'd0;
            emitted_packet_count <= 32'd0;
        end else begin
            if (retire_valid) retired_count <= retired_count + 1'b1;
            if (is_control_flow) control_flow_count <= control_flow_count + 1'b1;
            if (encoder_valid && encoder_ready) emitted_packet_count <= emitted_packet_count + 1'b1;
        end
    end
endmodule
