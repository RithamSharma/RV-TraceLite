`timescale 1ns/1ps
module tb_uart_tx;
    localparam int CLOCKS_PER_BIT=10;
    logic clk=0, reset=1, data_valid, data_ready, tx, busy;
    logic [7:0] data;
    int bit_index;

    always #5 clk=~clk;
    uart_tx #(.CLOCK_FREQUENCY(1000), .BAUD_RATE(100)) dut (.*);

    task automatic send_and_check(input logic [7:0] value);
        begin
            @(negedge clk); data=value; data_valid=1;
            @(posedge clk); #1;
            if (tx !== 0 || !busy) $fatal(1, "start bit missing");
            @(negedge clk); data_valid=0;
            repeat(CLOCKS_PER_BIT/2) @(posedge clk);
            if (tx !== 0) $fatal(1, "bad start bit center");
            repeat(CLOCKS_PER_BIT) @(posedge clk);
            for (bit_index=0; bit_index<8; bit_index++) begin
                if (tx !== value[bit_index])
                    $fatal(1, "data bit %0d got %b expected %b", bit_index, tx, value[bit_index]);
                repeat(CLOCKS_PER_BIT) @(posedge clk);
            end
            if (tx !== 1) $fatal(1, "bad stop bit");
            repeat(CLOCKS_PER_BIT) @(posedge clk);
            #1;
            if (!data_ready || busy || tx !== 1) $fatal(1, "UART did not return idle");
        end
    endtask

    initial begin
        data_valid=0; data=0;
        repeat(2) @(posedge clk);
        @(negedge clk); reset=0;
        send_and_check(8'ha5);
        send_and_check(8'h00);
        send_and_check(8'hff);
        $display("PASS tb_uart_tx");
        $finish;
    end
endmodule
