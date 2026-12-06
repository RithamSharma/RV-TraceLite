// Optional physical UART adapter. Its ready signal paces the same tested byte
// interface; a board integration must pulse flush after the final RVFI event.
module trace_v2_uart #(
    parameter DEPTH=64,
    parameter CLOCK_FREQUENCY=100000000,
    parameter BAUD_RATE=115200
) (
    input wire clk, reset, retire_valid, retire_trap, flush,
    input wire [31:0] retire_pc, retire_next_pc, retire_instruction,
    output wire uart_tx_out, overflow_sticky, idle,
    output wire [31:0] retired_count, dropped_retirements,
    output wire [$clog2(DEPTH+1)-1:0] fifo_high_watermark
);
    wire byte_valid, byte_ready, trace_idle, uart_busy;
    wire [7:0] byte_data;
    trace_v2 #(.DEPTH(DEPTH)) transport(.clk(clk),.reset(reset),
        .retire_valid(retire_valid),.retire_trap(retire_trap),.flush(flush),
        .retire_pc(retire_pc),.retire_next_pc(retire_next_pc),.retire_instruction(retire_instruction),
        .byte_valid(byte_valid),.byte_ready(byte_ready),.byte_data(byte_data),
        .overflow_sticky(overflow_sticky),.idle(trace_idle),.retired_count(retired_count),
        .dropped_retirements(dropped_retirements),.fifo_high_watermark(fifo_high_watermark));
    uart_tx #(.CLOCK_FREQUENCY(CLOCK_FREQUENCY),.BAUD_RATE(BAUD_RATE)) transmitter(
        .clk(clk),.reset(reset),.data_valid(byte_valid),.data_ready(byte_ready),
        .data(byte_data),.tx(uart_tx_out),.busy(uart_busy));
    assign idle=trace_idle && !uart_busy;
endmodule
