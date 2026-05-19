`timescale 1ns/1ps
module tb_trace_event_visualizer;
    import rvtrace_pkg::*;
    logic clk = 0, reset = 1, event_valid;
    event_kind_t event_kind;
    logic [3:0] leds;
    logic replay_active, overflow_sticky;
    logic [3:0] expected [0:3];
    logic [3:0] previous_leds;
    int observed, cycles;

    always #5 clk = ~clk;

    trace_event_visualizer #(
        .DEPTH(4), .SHOW_CYCLES(3), .GAP_CYCLES(2)
    ) dut (.*);

    task automatic send_event(input event_kind_t kind);
        begin
            @(negedge clk);
            event_kind = kind;
            event_valid = 1'b1;
            @(negedge clk);
            event_valid = 1'b0;
        end
    endtask

    initial begin
        event_valid = 0;
        event_kind = EVENT_SEQUENTIAL;
        expected[0] = 4'b0001;
        expected[1] = 4'b0100;
        expected[2] = 4'b1000;
        expected[3] = 4'b1111;
        repeat (2) @(posedge clk);
        @(negedge clk); reset = 0;

        observed = 0;
        previous_leds = 0;
        fork
            begin
                send_event(EVENT_BRANCH);
                send_event(EVENT_CALL);
                send_event(EVENT_RETURN);
                send_event(EVENT_TRAP);
            end
            begin
                for (cycles = 0; cycles < 80 && observed < 4; cycles++) begin
                    @(posedge clk); #1;
                    if (leds != 0 && previous_leds == 0) begin
                        if (leds !== expected[observed])
                            $fatal(1, "replay %0d got %b expected %b", observed, leds, expected[observed]);
                        observed++;
                    end
                    previous_leds = leds;
                end
            end
        join
        if (observed != 4 || overflow_sticky)
            $fatal(1, "ordered replay failed observed=%0d overflow=%b", observed, overflow_sticky);

        @(negedge clk); reset = 1;
        repeat (2) @(posedge clk);
        @(negedge clk); reset = 0;
        @(negedge clk); event_valid = 1;
        repeat (8) begin
            event_kind = EVENT_BRANCH;
            @(negedge clk);
        end
        event_valid = 0;
        repeat (2) @(posedge clk);
        if (!overflow_sticky)
            $fatal(1, "missing visible replay overflow indication");

        $display("PASS tb_trace_event_visualizer");
        $finish;
    end
endmodule
