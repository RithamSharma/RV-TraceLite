`timescale 1ns/1ps
module picorv32_rvfi_adapter (
    input  logic        rvfi_valid,
    input  logic [31:0] rvfi_insn,
    input  logic [31:0] rvfi_pc_rdata,
    input  logic [31:0] rvfi_pc_wdata,
    input  logic        rvfi_trap,
    output logic        retire_valid,
    output logic [31:0] retire_instruction,
    output logic [31:0] retire_pc,
    output logic [31:0] retire_next_pc,
    output logic        retire_trap,
    output logic        retire_cause_valid,
    output logic [31:0] retire_cause
);
    always_comb begin
        retire_valid       = rvfi_valid;
        retire_instruction = rvfi_insn;
        retire_pc          = rvfi_pc_rdata;
        retire_next_pc     = rvfi_pc_wdata;
        retire_trap        = rvfi_trap;
        // PicoRV32's RVFI port reports trap occurrence but not an architectural cause.
        retire_cause_valid = 1'b0;
        retire_cause       = 32'd0;
    end
endmodule
