// RV32I control-flow blocks. Every frame is an independent sync point.
// Body byte order: kind, ordinal[4], start PC[4], count, branch count,
// packed branch outcomes, optional signed byte displacement.
module trace_v2_encoder (
    input wire clk, reset,
    input wire retire_valid, retire_trap,
    input wire [31:0] retire_pc, retire_next_pc, retire_instruction,
    input wire flush, // one pulse after the final retirement, never concurrent
    output reg frame_valid,
    input wire frame_ready,
    output reg [183:0] frame_body,
    output reg [4:0] frame_len,
    output reg [31:0] retired_count, dropped_retirements,
    output reg overflow_sticky,
    output wire idle
);
    reg [31:0] start_pc, last_next;
    reg [6:0] count, branches;
    reg [63:0] bitmap;
    reg end_pending;
    wire slot = !frame_valid || frame_ready;
    wire [6:0] opcode = retire_instruction[6:0];
    wire branch = opcode == 7'h63 && !retire_trap;
    wire indirect = opcode == 7'h67 && !retire_trap;
    wire [31:0] b_target = retire_pc + {{19{retire_instruction[31]}}, retire_instruction[31],
                               retire_instruction[7], retire_instruction[30:25], retire_instruction[11:8], 1'b0};
    wire [31:0] j_target = retire_pc + {{11{retire_instruction[31]}}, retire_instruction[31],
                               retire_instruction[19:12], retire_instruction[20], retire_instruction[30:21], 1'b0};
    wire unexpected = !retire_trap && !indirect &&
        (branch ? (retire_next_pc != retire_pc+4 && retire_next_pc != b_target) :
          (opcode == 7'h6f ? retire_next_pc != j_target : retire_next_pc != retire_pc+4));
    wire override_pc = retire_trap || indirect || unexpected;
    wire [31:0] delta = retire_next_pc - retire_pc;
    wire [2:0] delta_kind = (delta == {{24{delta[7]}}, delta[7:0]}) ? 3'd1 :
                           (delta == {{16{delta[15]}}, delta[15:0]}) ? 3'd2 : 3'd3;
    wire [2:0] kind = override_pc ? ((retire_trap || unexpected) ? delta_kind+3'd3 : delta_kind) : 3'd0;
    wire add_branch = branch && !override_pc;
    wire [6:0] next_branches = branches + {6'b0,add_branch};
    wire [63:0] next_bitmap = bitmap | ((add_branch && retire_next_pc != retire_pc+4) ? (64'b1 << branches) : 64'b0);
    wire [6:0] next_count = count + 1'b1;
    wire [31:0] block_pc = count == 0 ? retire_pc : start_pc;
    assign idle = !frame_valid && count == 0 && !end_pending;

    // All fields are little endian. Unused bytes are zero and never transmitted.
    task automatic emit;
        input [2:0] k;
        input [31:0] ordinal, pc;
        input [6:0] n, b;
        input [63:0] bits;
        input [31:0] displacement;
        reg [183:0] body;
        integer i, bytes_b, bytes_d;
        begin
            bytes_b = (int'(b)+7)/8;
            case (k)
                1,4: bytes_d=1;
                2,5: bytes_d=2;
                3,6: bytes_d=4;
                default: bytes_d=0;
            endcase
            body = 0;
            body[7:0] = {5'b0,k};
            body[39:8] = ordinal;
            body[71:40] = pc;
            body[79:72] = {1'b0,n};
            body[87:80] = {1'b0,b};
            for (i=0;i<8;i=i+1)
                if (i<bytes_b) body[(11+i)*8 +: 8] = bits[i*8 +: 8];
            for (i=0;i<4;i=i+1)
                if (i<bytes_d) body[(11+bytes_b+i)*8 +: 8] = displacement[i*8 +: 8];
            frame_body <= body;
            frame_len <= 5'(11+bytes_b+bytes_d);
            frame_valid <= 1;
        end
    endtask

    always @(posedge clk) begin
        if (reset) begin
            start_pc<=0; last_next<=0; count<=0; branches<=0; bitmap<=0;
            end_pending<=0; frame_valid<=0; frame_body<=0; frame_len<=0;
            retired_count<=0; dropped_retirements<=0; overflow_sticky<=0;
        end else begin
            if (slot) frame_valid<=0;
            if (retire_valid) begin
                retired_count<=retired_count+1;
                last_next<=retire_next_pc;
                if (count==0) start_pc<=retire_pc;
                if (override_pc || next_count==64) begin
                    if (slot) emit(kind, retired_count-{25'b0,count}, block_pc,
                                   next_count, next_branches, next_bitmap, delta);
                    else begin
                        dropped_retirements<=dropped_retirements+{25'b0,next_count};
                        overflow_sticky<=1;
                    end
                    count<=0; branches<=0; bitmap<=0;
                end else begin
                    count<=next_count; branches<=next_branches; bitmap<=next_bitmap;
                end
            end else if (flush) begin
                // End marker is retained until accepted, even following overflow.
                end_pending<=1;
            end else if (end_pending && slot) begin
                if (count!=0) begin
                    emit(0, retired_count-{25'b0,count}, start_pc, count, branches, bitmap, 0);
                    count<=0; branches<=0; bitmap<=0;
                end else begin
                    emit(7, retired_count, last_next, 0, 0, 0, 0);
                    end_pending<=0;
                end
            end
        end
    end
endmodule
