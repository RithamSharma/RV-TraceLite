`timescale 1ns/1ps
module tb_trace_fifo;
    localparam int WIDTH=16;
    localparam int DEPTH=5;
    logic clk=0, reset;
    logic in_valid, in_ready, out_valid, out_ready;
    logic [WIDTH-1:0] in_data, out_data;
    logic [$clog2(DEPTH+1)-1:0] occupancy, high_watermark;
    logic overflow_attempt, underflow_attempt;
    logic [WIDTH-1:0] model [0:4095];
    int model_head, model_tail, model_count;
    int cycle, seed;
    logic expected_push, expected_pop;

    always #5 clk = ~clk;
    trace_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);

    task automatic drive_and_check(input logic v, input logic r, input logic [WIDTH-1:0] d);
        logic [WIDTH-1:0] expected_data;
        begin
            @(negedge clk); in_valid=v; out_ready=r; in_data=d; #1;
            expected_push = in_valid && in_ready;
            expected_pop = out_valid && out_ready;
            if (out_valid && out_data !== model[model_head])
                $fatal(1, "FIFO ordering failure: got %h expected %h", out_data, model[model_head]);
            expected_data = out_data;
            @(posedge clk); #1;
            if (expected_pop) model_head++;
            if (expected_push) begin model[model_tail]=d; model_tail++; end
            case ({expected_push,expected_pop})
                2'b10: model_count++;
                2'b01: model_count--;
                default: model_count=model_count;
            endcase
            if (occupancy !== model_count)
                $fatal(1, "occupancy got %0d expected %0d", occupancy, model_count);
            if (model_count < 0 || model_count > DEPTH)
                $fatal(1, "model bounds failure");
        end
    endtask

    initial begin
        reset=1; in_valid=0; out_ready=0; in_data=0;
        model_head=0; model_tail=0; model_count=0; seed=32'h52565446;
        repeat(2) @(posedge clk); reset=0;
        for (cycle=0; cycle<DEPTH; cycle++) drive_and_check(1,0,16'h1000+cycle);
        drive_and_check(1,0,16'hdead);
        if (!overflow_attempt) $fatal(1, "missing overflow attempt indication");
        drive_and_check(1,1,16'h2000);
        for (cycle=0; cycle<DEPTH; cycle++) drive_and_check(0,1,0);
        drive_and_check(0,1,0);
        if (!underflow_attempt) $fatal(1, "missing underflow attempt indication");
        for (cycle=0; cycle<1000; cycle++)
            drive_and_check($urandom(seed)&1, $urandom(seed)&1, $urandom(seed));
        while (model_count) drive_and_check(0,1,0);
        if (high_watermark !== DEPTH) $fatal(1, "high watermark got %0d", high_watermark);
        $display("PASS tb_trace_fifo (seed=%0d)", seed);
        $finish;
    end
endmodule
