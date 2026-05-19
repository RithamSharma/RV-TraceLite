`timescale 1ns/1ps
module uart_tx #(
    parameter int unsigned CLOCK_FREQUENCY = 100_000_000,
    parameter int unsigned BAUD_RATE = 115_200,
    localparam int unsigned CLOCKS_PER_BIT = (CLOCK_FREQUENCY + BAUD_RATE/2) / BAUD_RATE,
    localparam int unsigned COUNTER_WIDTH = (CLOCKS_PER_BIT <= 2) ? 1 : $clog2(CLOCKS_PER_BIT)
) (
    input  logic       clk,
    input  logic       reset,
    input  logic       data_valid,
    output logic       data_ready,
    input  logic [7:0] data,
    output logic       tx,
    output logic       busy
);
    typedef enum logic [1:0] {IDLE, START_BIT, DATA_BITS, STOP_BIT} state_t;
    state_t state;
    logic [COUNTER_WIDTH-1:0] clock_counter;
    logic [2:0] bit_index;
    logic [7:0] shift_register;

    assign data_ready = (state == IDLE);
    assign busy = (state != IDLE);

    always_ff @(posedge clk) begin
        if (reset) begin
            state          <= IDLE;
            tx             <= 1'b1;
            clock_counter  <= '0;
            bit_index      <= '0;
            shift_register <= '0;
        end else begin
            case (state)
                IDLE: begin
                    tx <= 1'b1;
                    if (data_valid) begin
                        shift_register <= data;
                        clock_counter  <= '0;
                        bit_index      <= '0;
                        tx             <= 1'b0;
                        state          <= START_BIT;
                    end
                end
                START_BIT: begin
                    if (clock_counter == CLOCKS_PER_BIT - 1) begin
                        clock_counter <= '0;
                        tx            <= shift_register[0];
                        state         <= DATA_BITS;
                    end else begin
                        clock_counter <= clock_counter + 1'b1;
                    end
                end
                DATA_BITS: begin
                    if (clock_counter == CLOCKS_PER_BIT - 1) begin
                        clock_counter <= '0;
                        if (bit_index == 3'd7) begin
                            tx    <= 1'b1;
                            state <= STOP_BIT;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                            tx        <= shift_register[bit_index + 1'b1];
                        end
                    end else begin
                        clock_counter <= clock_counter + 1'b1;
                    end
                end
                STOP_BIT: begin
                    if (clock_counter == CLOCKS_PER_BIT - 1) begin
                        clock_counter <= '0;
                        state         <= IDLE;
                    end else begin
                        clock_counter <= clock_counter + 1'b1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end

    initial begin
        if (CLOCKS_PER_BIT < 2)
            $error("uart_tx requires CLOCK_FREQUENCY/BAUD_RATE >= 2");
    end
endmodule
