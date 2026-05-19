`timescale 1ns/1ps
module rvtrace_core_system #(
    parameter MEM_FILE = "software/build/trace_demo.hex",
    parameter int unsigned MEMORY_WORDS = 1024
) (
    input  logic                    clk,
    input  logic                    reset,
    output logic                    core_trap,
    output logic                    retire_valid,
    output logic [31:0]             retire_instruction,
    output logic [31:0]             retire_pc,
    output logic [31:0]             retire_next_pc,
    output logic                    retire_trap,
    output logic                    retire_cause_valid,
    output logic [31:0]             retire_cause,
    output rvtrace_pkg::event_kind_t event_kind,
    output logic                    branch_taken,
    output logic                    is_control_flow,
    output logic                    result_valid,
    output logic [31:0]             result_value
);
    logic mem_valid, mem_instr, mem_ready;
    logic [31:0] mem_addr, mem_wdata, mem_rdata;
    logic [3:0] mem_wstrb;
    logic rvfi_valid, rvfi_trap;
    logic [31:0] rvfi_insn, rvfi_pc_rdata, rvfi_pc_wdata;
    logic classification_valid;

    picorv32 #(
        .ENABLE_COUNTERS(0),
        .ENABLE_COUNTERS64(0),
        .COMPRESSED_ISA(0),
        .ENABLE_IRQ(0),
        .ENABLE_TRACE(0),
        .CATCH_MISALIGN(1),
        .CATCH_ILLINSN(1),
        .PROGADDR_RESET(32'h0000_0000),
        .STACKADDR(32'h0000_0400)
    ) core (
        .clk(clk), .resetn(!reset), .trap(core_trap),
        .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb), .mem_rdata(mem_rdata),
        .mem_la_read(), .mem_la_write(), .mem_la_addr(), .mem_la_wdata(), .mem_la_wstrb(),
        .pcpi_valid(), .pcpi_insn(), .pcpi_rs1(), .pcpi_rs2(),
        .pcpi_wr(1'b0), .pcpi_rd(32'd0), .pcpi_wait(1'b0), .pcpi_ready(1'b0),
        .irq(32'd0), .eoi(),
        .rvfi_valid(rvfi_valid), .rvfi_order(), .rvfi_insn(rvfi_insn),
        .rvfi_trap(rvfi_trap), .rvfi_halt(), .rvfi_intr(), .rvfi_mode(), .rvfi_ixl(),
        .rvfi_rs1_addr(), .rvfi_rs2_addr(), .rvfi_rs1_rdata(), .rvfi_rs2_rdata(),
        .rvfi_rd_addr(), .rvfi_rd_wdata(), .rvfi_pc_rdata(rvfi_pc_rdata),
        .rvfi_pc_wdata(rvfi_pc_wdata), .rvfi_mem_addr(), .rvfi_mem_rmask(),
        .rvfi_mem_wmask(), .rvfi_mem_rdata(), .rvfi_mem_wdata(),
        .rvfi_csr_mcycle_rmask(), .rvfi_csr_mcycle_wmask(),
        .rvfi_csr_mcycle_rdata(), .rvfi_csr_mcycle_wdata(),
        .rvfi_csr_minstret_rmask(), .rvfi_csr_minstret_wmask(),
        .rvfi_csr_minstret_rdata(), .rvfi_csr_minstret_wdata(),
        .trace_valid(), .trace_data()
    );

    simple_memory #(.WORDS(MEMORY_WORDS), .MEM_FILE(MEM_FILE)) memory (
        .clk(clk), .reset(reset), .mem_valid(mem_valid), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata), .result_valid(result_valid), .result_value(result_value)
    );

    picorv32_rvfi_adapter adapter (
        .rvfi_valid(rvfi_valid), .rvfi_insn(rvfi_insn), .rvfi_pc_rdata(rvfi_pc_rdata),
        .rvfi_pc_wdata(rvfi_pc_wdata), .rvfi_trap(rvfi_trap),
        .retire_valid(retire_valid), .retire_instruction(retire_instruction),
        .retire_pc(retire_pc), .retire_next_pc(retire_next_pc), .retire_trap(retire_trap),
        .retire_cause_valid(retire_cause_valid), .retire_cause(retire_cause)
    );

    retire_classifier classifier (
        .retire_valid(retire_valid), .retire_pc(retire_pc),
        .retire_instruction(retire_instruction), .retire_next_pc(retire_next_pc),
        .retire_trap(retire_trap), .classification_valid(classification_valid),
        .event_kind(event_kind), .branch_taken(branch_taken), .is_control_flow(is_control_flow)
    );
endmodule
