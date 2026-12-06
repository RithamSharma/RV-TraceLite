// Comparable v1 synthesis wrapper, excluding UART and CPU in both versions.
module trace_v1_transport #(parameter DEPTH=64) (
    input wire clk, reset, retire_valid, retire_trap,
    input wire [31:0] retire_pc, retire_next_pc, retire_instruction,
    output wire byte_valid, input wire byte_ready, output wire [7:0] byte_data,
    output wire overflow_sticky, idle,
    output wire [$clog2(DEPTH+1)-1:0] fifo_high_watermark
);
    rvtrace_pkg::event_kind_t kind;
    wire taken, enc_valid,enc_ready,fifo_valid,fifo_ready,active;
    wire [127:0] enc_data,fifo_data;
    retire_classifier classifier(.retire_valid(retire_valid),.retire_pc(retire_pc),
        .retire_instruction(retire_instruction),.retire_next_pc(retire_next_pc),
        .retire_trap(retire_trap),.classification_valid(),.event_kind(kind),
        .branch_taken(taken),.is_control_flow());
    trace_packet_encoder encoder(.clk(clk),.reset(reset),.retire_valid(retire_valid),
        .event_kind(kind),.branch_taken(taken),.retire_pc(retire_pc),
        .retire_next_pc(retire_next_pc),.retire_cause_valid(1'b0),.retire_cause(32'b0),
        .packet_valid(enc_valid),.packet_ready(enc_ready),.packet_data(enc_data),
        .overflow_sticky(overflow_sticky),.dropped_event_count());
    trace_fifo #(.DEPTH(DEPTH)) fifo(.clk(clk),.reset(reset),
        .in_valid(enc_valid),.in_ready(enc_ready),.in_data(enc_data),
        .out_valid(fifo_valid),.out_ready(fifo_ready),.out_data(fifo_data),
        .occupancy(),.high_watermark(fifo_high_watermark),.overflow_attempt(),.underflow_attempt());
    packet_serializer serializer(.clk(clk),.reset(reset),.packet_valid(fifo_valid),
        .packet_ready(fifo_ready),.packet_data(fifo_data),.byte_valid(byte_valid),
        .byte_ready(byte_ready),.byte_data(byte_data),.active(active));
    assign idle=!enc_valid && !fifo_valid && !active;
endmodule
