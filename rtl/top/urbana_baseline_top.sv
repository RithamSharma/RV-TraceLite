`timescale 1ns/1ps
module urbana_baseline_top #(
    parameter MEM_FILE = "software/build/trace_demo.hex"
) (
    input  logic       CLK_100MHZ,
    input  logic       BTN0,
    // Logical FPGA TX; constrained to the FTDI bridge's UART_RXD net (A16).
    output logic       UART_TXD,
    output logic [3:0] LED
);
    logic reset, core_trap;
    logic mem_valid, mem_instr, mem_ready;
    logic [31:0] mem_addr, mem_wdata, mem_rdata;
    logic [3:0] mem_wstrb;
    logic result_valid;
    logic [31:0] result_value;
    logic [25:0] heartbeat_counter;

    reset_conditioner reset_input (
        .clk(CLK_100MHZ), .asynchronous_button(BTN0), .reset(reset)
    );

    picorv32 #(
        .ENABLE_COUNTERS(0), .ENABLE_COUNTERS64(0), .COMPRESSED_ISA(0),
        .ENABLE_IRQ(0), .ENABLE_TRACE(0), .CATCH_MISALIGN(1), .CATCH_ILLINSN(1),
        .PROGADDR_RESET(32'd0), .STACKADDR(32'h0000_0400)
    ) core (
        .clk(CLK_100MHZ), .resetn(!reset), .trap(core_trap),
        .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb), .mem_rdata(mem_rdata),
        .mem_la_read(), .mem_la_write(), .mem_la_addr(), .mem_la_wdata(), .mem_la_wstrb(),
        .pcpi_valid(), .pcpi_insn(), .pcpi_rs1(), .pcpi_rs2(),
        .pcpi_wr(1'b0), .pcpi_rd(32'd0), .pcpi_wait(1'b0), .pcpi_ready(1'b0),
        .irq(32'd0), .eoi(), .trace_valid(), .trace_data()
    );

    simple_memory memory (
        .clk(CLK_100MHZ), .reset(reset), .mem_valid(mem_valid), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata), .result_valid(result_valid), .result_value(result_value)
    );

    always_ff @(posedge CLK_100MHZ) begin
        if (reset) heartbeat_counter <= '0;
        else heartbeat_counter <= heartbeat_counter + 1'b1;
    end

    assign UART_TXD = 1'b1;
    assign LED[0] = heartbeat_counter[25];
    assign LED[1] = result_valid;
    assign LED[2] = 1'b0;
    assign LED[3] = core_trap;
endmodule
