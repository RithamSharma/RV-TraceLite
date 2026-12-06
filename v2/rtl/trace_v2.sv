// Encoder, bounded packet FIFO and byte serializer. No processor stalls.
module trace_v2 #(parameter DEPTH=64) (
    input wire clk, reset, retire_valid, retire_trap, flush,
    input wire [31:0] retire_pc, retire_next_pc, retire_instruction,
    output wire byte_valid, input wire byte_ready, output wire [7:0] byte_data,
    output wire [31:0] retired_count, dropped_retirements,
    output wire overflow_sticky, idle,
    output reg [$clog2(DEPTH+1)-1:0] fifo_high_watermark
);
    localparam PW=$clog2(DEPTH);
    reg [188:0] memory [0:DEPTH-1];
    reg [PW-1:0] wr, rd;
    reg [$clog2(DEPTH+1)-1:0] occupancy;
    wire enc_valid, enc_ready, enc_idle, serializer_active, ser_ready;
    wire [183:0] body;
    wire [4:0] len;
    wire [188:0] out_frame=memory[rd];
    wire pop=occupancy!=0 && ser_ready;
    wire push=enc_valid && enc_ready;
    assign enc_ready=occupancy<DEPTH || pop;
    assign idle=enc_idle && occupancy==0 && !serializer_active;
    trace_v2_encoder encoder(.clk(clk),.reset(reset),.retire_valid(retire_valid),
        .retire_trap(retire_trap),.retire_pc(retire_pc),.retire_next_pc(retire_next_pc),
        .retire_instruction(retire_instruction),.flush(flush),.frame_valid(enc_valid),
        .frame_ready(enc_ready),.frame_body(body),.frame_len(len),.retired_count(retired_count),
        .dropped_retirements(dropped_retirements),.overflow_sticky(overflow_sticky),.idle(enc_idle));
    trace_v2_serializer serializer(.clk(clk),.reset(reset),.frame_valid(occupancy!=0),
        .frame_ready(ser_ready),.frame_body(out_frame[183:0]),.frame_len(out_frame[188:184]),
        .byte_valid(byte_valid),.byte_ready(byte_ready),.byte_data(byte_data),.active(serializer_active));
    always @(posedge clk) begin
        if(reset) begin wr<=0; rd<=0; occupancy<=0; fifo_high_watermark<=0; end
        else begin
            if(push) begin memory[wr]<={len,body}; wr<=wr==DEPTH-1 ? 0 : wr+1'b1; end
            if(pop) rd<=rd==DEPTH-1 ? 0 : rd+1'b1;
            case ({push,pop})
                2'b10: begin
                    occupancy<=occupancy+1'b1;
                    if(occupancy+1'b1>fifo_high_watermark) fifo_high_watermark<=occupancy+1'b1;
                end
                2'b01: occupancy<=occupancy-1'b1;
                default: occupancy<=occupancy;
            endcase
        end
    end
endmodule
