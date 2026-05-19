`timescale 1ns/1ps
module reset_conditioner #(
    parameter int unsigned DEBOUNCE_CYCLES = 1_000_000,
    parameter int unsigned POWER_ON_CYCLES = 1_000_000,
    localparam int unsigned DB_WIDTH = (DEBOUNCE_CYCLES <= 2) ? 1 : $clog2(DEBOUNCE_CYCLES),
    localparam int unsigned POR_WIDTH = (POWER_ON_CYCLES <= 2) ? 1 : $clog2(POWER_ON_CYCLES + 1)
) (
    input  logic clk,
    input  logic asynchronous_button,
    output logic reset
);
    (* ASYNC_REG = "TRUE" *) logic [1:0] synchronizer = 2'b11;
    logic debounced_button = 1'b0;
    logic [DB_WIDTH-1:0] debounce_counter = '0;
    logic [POR_WIDTH-1:0] power_on_counter = '0;

    assign reset = debounced_button || (power_on_counter < POWER_ON_CYCLES);

    always_ff @(posedge clk) begin
        synchronizer <= {synchronizer[0], asynchronous_button};

        if (power_on_counter < POWER_ON_CYCLES)
            power_on_counter <= power_on_counter + 1'b1;

        if (synchronizer[1] == debounced_button) begin
            debounce_counter <= '0;
        end else if (debounce_counter == DEBOUNCE_CYCLES - 1) begin
            debounced_button <= synchronizer[1];
            debounce_counter <= '0;
        end else begin
            debounce_counter <= debounce_counter + 1'b1;
        end
    end

    initial begin
        if (DEBOUNCE_CYCLES < 2 || POWER_ON_CYCLES < 2)
            $error("reset_conditioner cycle parameters must be at least 2");
    end
endmodule
