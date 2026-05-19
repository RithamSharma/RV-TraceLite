`timescale 1ns/1ps
module packet_serializer #(
    parameter int unsigned PACKET_BITS = 128,
    localparam int unsigned PACKET_BYTES = PACKET_BITS / 8,
    localparam int unsigned INDEX_WIDTH = (PACKET_BYTES <= 2) ? 1 : $clog2(PACKET_BYTES)
) (
    input  logic                   clk,
    input  logic                   reset,
    input  logic                   packet_valid,
    output logic                   packet_ready,
    input  logic [PACKET_BITS-1:0] packet_data,
    output logic                   byte_valid,
    input  logic                   byte_ready,
    output logic [7:0]             byte_data,
    output logic                   active
);
    logic [PACKET_BITS-1:0] packet_register;
    logic [INDEX_WIDTH-1:0] byte_index;

    assign packet_ready = !active;
    assign byte_valid = active;
    assign byte_data = packet_register[byte_index*8 +: 8];

    always_ff @(posedge clk) begin
        if (reset) begin
            packet_register <= '0;
            byte_index      <= '0;
            active          <= 1'b0;
        end else begin
            if (!active && packet_valid) begin
                packet_register <= packet_data;
                byte_index      <= '0;
                active          <= 1'b1;
            end else if (active && byte_ready) begin
                if (byte_index == PACKET_BYTES - 1) begin
                    active <= 1'b0;
                end else begin
                    byte_index <= byte_index + 1'b1;
                end
            end
        end
    end

    initial begin
        if ((PACKET_BITS % 8) != 0)
            $error("packet_serializer PACKET_BITS must be byte aligned");
    end
endmodule
