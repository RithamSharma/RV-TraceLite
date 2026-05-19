`timescale 1ns/1ps
module trace_fifo #(
    parameter int unsigned WIDTH = 128,
    parameter int unsigned DEPTH = 16,
    localparam int unsigned PTR_WIDTH = (DEPTH <= 2) ? 1 : $clog2(DEPTH),
    localparam int unsigned COUNT_WIDTH = $clog2(DEPTH + 1)
) (
    input  logic                   clk,
    input  logic                   reset,
    input  logic                   in_valid,
    output logic                   in_ready,
    input  logic [WIDTH-1:0]       in_data,
    output logic                   out_valid,
    input  logic                   out_ready,
    output logic [WIDTH-1:0]       out_data,
    output logic [COUNT_WIDTH-1:0] occupancy,
    output logic [COUNT_WIDTH-1:0] high_watermark,
    output logic                   overflow_attempt,
    output logic                   underflow_attempt
);
    // Prefer BRAM for the wide FPGA trace buffer. Implementation reports remain
    // authoritative because Vivado can select distributed RAM for this access pattern.
    (* ram_style = "block" *) logic [WIDTH-1:0] memory [0:DEPTH-1];
    logic [PTR_WIDTH-1:0] write_pointer;
    logic [PTR_WIDTH-1:0] read_pointer;
    logic push;
    logic pop;

    assign out_valid = (occupancy != 0);
    assign in_ready  = (occupancy != DEPTH) || (out_ready && out_valid);
    assign out_data  = memory[read_pointer];
    assign push = in_valid && in_ready;
    assign pop  = out_valid && out_ready;

    always_ff @(posedge clk) begin
        if (reset) begin
            write_pointer    <= '0;
            read_pointer     <= '0;
            occupancy        <= '0;
            high_watermark   <= '0;
            overflow_attempt <= 1'b0;
            underflow_attempt <= 1'b0;
        end else begin
            overflow_attempt  <= in_valid && !in_ready;
            underflow_attempt <= out_ready && !out_valid;

            if (push) begin
                memory[write_pointer] <= in_data;
                write_pointer <= (write_pointer == DEPTH - 1) ? '0 : write_pointer + 1'b1;
            end
            if (pop)
                read_pointer <= (read_pointer == DEPTH - 1) ? '0 : read_pointer + 1'b1;

            case ({push, pop})
                2'b10: occupancy <= occupancy + 1'b1;
                2'b01: occupancy <= occupancy - 1'b1;
                default: occupancy <= occupancy;
            endcase

            if (push && !pop && ((occupancy + 1'b1) > high_watermark))
                high_watermark <= occupancy + 1'b1;
        end
    end

    initial begin
        if (DEPTH < 2)
            $error("trace_fifo DEPTH must be at least 2");
    end
endmodule
