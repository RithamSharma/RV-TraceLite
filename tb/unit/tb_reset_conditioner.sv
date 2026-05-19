`timescale 1ns/1ps
module tb_reset_conditioner;
    logic clk=0, asynchronous_button=0, reset;
    always #5 clk=~clk;
    reset_conditioner #(.DEBOUNCE_CYCLES(4), .POWER_ON_CYCLES(5)) dut (.*);
    initial begin
        repeat(4) @(posedge clk); if (!reset) $fatal(1, "power-on reset ended early");
        repeat(3) @(posedge clk); #1; if (reset) $fatal(1, "power-on reset did not clear");
        @(negedge clk); asynchronous_button=1;
        repeat(3) @(posedge clk); #1; if (reset) $fatal(1, "button was not debounced");
        repeat(3) @(posedge clk); #1; if (!reset) $fatal(1, "button did not assert reset");
        @(negedge clk); asynchronous_button=0;
        repeat(3) @(posedge clk); #1; if (!reset) $fatal(1, "release was not debounced");
        repeat(3) @(posedge clk); #1; if (reset) $fatal(1, "reset did not release");
        $display("PASS tb_reset_conditioner");
        $finish;
    end
endmodule
