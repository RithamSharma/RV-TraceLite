`timescale 1ns/1ps
module urbana_rvtrace_top #(
    parameter int unsigned CLOCK_FREQUENCY = 100_000_000,
    parameter int unsigned BAUD_RATE = 115_200,
    parameter MEM_FILE = "software/build/trace_demo.hex"
) (
    input  logic       CLK_100MHZ,
    input  logic       BTN0,
    // Logical FPGA TX; constrained to the FTDI bridge's UART_RXD net (A16).
    output logic       UART_TXD,
    output logic [3:0] LED
);
    logic reset;
    logic core_trap, trace_overflow, trace_activity, transport_idle;
    logic visualizer_active, visualizer_overflow;
    logic [3:0] visualizer_leds;
    logic result_valid;
    logic [31:0] result_value, retired_count, control_flow_count, emitted_packet_count;
    logic [15:0] fifo_high_watermark;
    logic [25:0] heartbeat_counter;

    reset_conditioner reset_input (
        .clk(CLK_100MHZ), .asynchronous_button(BTN0), .reset(reset)
    );

    rvtrace_uart_system #(
        .MEM_FILE(MEM_FILE), .CLOCK_FREQUENCY(CLOCK_FREQUENCY),
        .BAUD_RATE(BAUD_RATE), .FIFO_DEPTH(64), .SYNC_INTERVAL(256)
    ) system (
        .clk(CLK_100MHZ), .reset(reset), .uart_tx_out(UART_TXD),
        .core_trap(core_trap), .trace_overflow(trace_overflow),
        .trace_activity(trace_activity), .transport_idle(transport_idle),
        .result_valid(result_valid), .result_value(result_value),
        .retired_count(retired_count), .control_flow_count(control_flow_count),
        .emitted_packet_count(emitted_packet_count),
        .fifo_high_watermark(fifo_high_watermark),
        .visualizer_leds(visualizer_leds), .visualizer_active(visualizer_active),
        .visualizer_overflow(visualizer_overflow)
    );

    always_ff @(posedge CLK_100MHZ) begin
        if (reset)
            heartbeat_counter <= '0;
        else
            heartbeat_counter <= heartbeat_counter + 1'b1;
    end

    assign LED = (trace_overflow || visualizer_overflow) ? 4'b1010 :
                 visualizer_active ? visualizer_leds :
                 {core_trap, 2'b00, heartbeat_counter[25]};
endmodule
