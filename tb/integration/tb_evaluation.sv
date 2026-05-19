`timescale 1ns/1ps
`ifndef WORKLOAD_FILE
`define WORKLOAD_FILE "software/build/sequential.hex"
`endif
`ifndef EXPECTED_RESULT
`define EXPECTED_RESULT 64
`endif
`ifndef WORKLOAD_ID
`define WORKLOAD_ID 0
`endif
module tb_evaluation;
    logic clk=0, reset=1;
    logic uart_tx_out, core_trap, trace_overflow, trace_activity, transport_idle, result_valid;
    logic visualizer_active, visualizer_overflow;
    logic [3:0] visualizer_leds;
    logic [31:0] result_value, retired_count, control_flow_count, emitted_packet_count;
    logic [15:0] fifo_high_watermark;
    int cycles;
    always #5 clk=~clk;

    rvtrace_uart_system #(
        .MEM_FILE(`WORKLOAD_FILE), .CLOCK_FREQUENCY(1000), .BAUD_RATE(100),
        .FIFO_DEPTH(64), .SYNC_INTERVAL(256)
    ) dut (.*);

    initial begin
        repeat(5) @(posedge clk);
        @(negedge clk); reset=0;
        for (cycles=0; cycles<100000; cycles++) begin
            @(posedge clk); #1;
            if (result_valid && result_value !== `EXPECTED_RESULT)
                $fatal(1, "workload result %0d expected %0d", result_value, `EXPECTED_RESULT);
            if (core_trap && transport_idle) begin
                if (trace_overflow) $fatal(1, "evaluation workload overflowed");
                $display("EVAL,%0d,%0d,%0d,%0d,%0d,%0d",
                         `WORKLOAD_ID, retired_count, control_flow_count,
                         emitted_packet_count, fifo_high_watermark, result_value);
                $finish;
            end
        end
        $fatal(1, "evaluation timeout");
    end
endmodule
