`timescale 1ns/1ps
`ifndef IMAGE
`define IMAGE "software/build/sequential.hex"
`endif
`ifndef DEPTH
`define DEPTH 64
`endif
`ifndef BYTE_PERIOD
`define BYTE_PERIOD 1
`endif
module tb_core;
    reg clk=0, reset=1, flush=0;
    always #5 clk=~clk;
    wire core_trap, retire_valid, retire_trap, retire_cause_valid, branch_taken, is_control_flow, result_valid;
    wire [31:0] retire_instruction, retire_pc, retire_next_pc, retire_cause, result_value;
    rvtrace_pkg::event_kind_t event_kind;
    rvtrace_core_system #(.MEM_FILE(`IMAGE)) cpu(.*);
    wire byte_valid, overflow_sticky, idle;
    wire [7:0] byte_data;
    wire [31:0] retired_count, dropped_retirements;
    wire [$clog2(`DEPTH+1)-1:0] fifo_high_watermark;
    integer cycle=0, halt_cycles=0, writes=0;
    reg [31:0] result=0;
    wire byte_ready=(cycle % `BYTE_PERIOD)==0;
    trace_v2 #(.DEPTH(`DEPTH)) dut(.*);
    always @(posedge clk) if (!reset) begin
        cycle<=cycle+1;
        if(retire_valid)
          $display("RET,%08x,%08x,%08x,%0d",retire_pc,retire_instruction,retire_next_pc,retire_trap);
        if(byte_valid && byte_ready) $display("BYTE,%02x",byte_data);
        if(result_valid) begin result<=result_value; writes<=writes+1; end
        // Let the final RVFI event settle before the explicit flush.
        if(core_trap) halt_cycles<=halt_cycles+1;
        if(halt_cycles==8) flush<=1;
        else flush<=0;
        if(halt_cycles>12 && idle) begin
            if(writes!=1) $fatal(1,"expected exactly one result write");
            $display("STAT,%0d,%0d,%0d,%0d,%0d,%0d",retired_count,dropped_retirements,
                       fifo_high_watermark,overflow_sticky,result,cycle);
            $finish;
        end
        if(cycle>5000000) $fatal(1,"timeout");
    end
    initial begin repeat(5) @(negedge clk); reset=0; end
endmodule
