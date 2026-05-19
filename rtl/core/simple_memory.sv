`timescale 1ns/1ps
module simple_memory #(
    parameter int unsigned WORDS = 1024,
    parameter MEM_FILE = "software/build/trace_demo.hex",
    parameter logic [31:0] RESULT_ADDR = 32'h0000_0300
) (
    input  logic        clk,
    input  logic        reset,
    input  logic        mem_valid,
    output logic        mem_ready,
    input  logic [31:0] mem_addr,
    input  logic [31:0] mem_wdata,
    input  logic [3:0]  mem_wstrb,
    output logic [31:0] mem_rdata,
    output logic        result_valid,
    output logic [31:0] result_value
);
    localparam int ADDR_BITS = $clog2(WORDS);
    logic [31:0] memory [0:WORDS-1];
    integer index;

    initial begin
        for (index = 0; index < WORDS; index = index + 1)
            memory[index] = 32'd0;
        if (MEM_FILE != "")
            $readmemh(MEM_FILE, memory);
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            mem_ready   <= 1'b0;
            mem_rdata   <= 32'd0;
            result_valid <= 1'b0;
            result_value <= 32'd0;
        end else begin
            mem_ready    <= 1'b0;
            result_valid <= 1'b0;
            if (mem_valid && !mem_ready) begin
                mem_ready <= 1'b1;
                if (mem_addr[31:2] < WORDS) begin
                    if (mem_wstrb[0]) memory[mem_addr[ADDR_BITS+1:2]][7:0]   <= mem_wdata[7:0];
                    if (mem_wstrb[1]) memory[mem_addr[ADDR_BITS+1:2]][15:8]  <= mem_wdata[15:8];
                    if (mem_wstrb[2]) memory[mem_addr[ADDR_BITS+1:2]][23:16] <= mem_wdata[23:16];
                    if (mem_wstrb[3]) memory[mem_addr[ADDR_BITS+1:2]][31:24] <= mem_wdata[31:24];
                    if (mem_wstrb == 4'd0)
                        mem_rdata <= memory[mem_addr[ADDR_BITS+1:2]];
                end else begin
                    mem_rdata <= 32'd0;
                end
                if ((mem_addr == RESULT_ADDR) && (mem_wstrb == 4'b1111)) begin
                    result_valid <= 1'b1;
                    result_value <= mem_wdata;
                end
            end
        end
    end
endmodule
