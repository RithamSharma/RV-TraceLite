`timescale 1ns/1ps
module tb_picorv32_retirement;
    import rvtrace_pkg::*;
    logic clk=0, reset=1;
    logic core_trap, retire_valid, retire_trap, retire_cause_valid;
    logic [31:0] retire_instruction, retire_pc, retire_next_pc, retire_cause;
    event_kind_t event_kind;
    logic branch_taken, is_control_flow, result_valid;
    logic [31:0] result_value;
    logic [31:0] expected_memory [0:1023];
    int retire_count, branch_taken_count, branch_not_taken_count;
    int call_count, return_count, jump_count, trap_count, cycles;

    always #5 clk=~clk;
    rvtrace_core_system dut (.*);

    initial begin
        $readmemh("software/build/trace_demo.hex", expected_memory);
        retire_count=0; branch_taken_count=0; branch_not_taken_count=0;
        call_count=0; return_count=0; jump_count=0; trap_count=0;
        repeat(5) @(posedge clk);
        @(negedge clk); reset=0;
        for (cycles=0; cycles<5000; cycles++) begin
            @(posedge clk); #1;
            if (retire_valid) begin
                retire_count++;
                if (retire_pc[1:0] != 0 || retire_pc >= 4096)
                    $fatal(1, "bad retired PC %h", retire_pc);
                if (retire_instruction !== expected_memory[retire_pc >> 2])
                    $fatal(1, "PC %h retired %h expected %h", retire_pc,
                           retire_instruction, expected_memory[retire_pc >> 2]);
                case (event_kind)
                    EVENT_BRANCH: if (branch_taken) branch_taken_count++; else branch_not_taken_count++;
                    EVENT_CALL: call_count++;
                    EVENT_RETURN: return_count++;
                    EVENT_DIRECT_JUMP: jump_count++;
                    EVENT_TRAP: trap_count++;
                    default: ;
                endcase
            end
            if (result_valid && result_value !== 32'd9)
                $fatal(1, "program result %0d expected 9", result_value);
            if (core_trap && trap_count > 0) begin
                if (retire_count != 24) $fatal(1, "retire count %0d expected 24", retire_count);
                if (branch_taken_count != 2 || branch_not_taken_count != 1)
                    $fatal(1, "branch outcomes taken=%0d not=%0d", branch_taken_count, branch_not_taken_count);
                if (call_count != 2 || return_count != 2 || jump_count != 1 || trap_count != 1)
                    $fatal(1, "control counts call=%0d return=%0d jump=%0d trap=%0d",
                           call_count, return_count, jump_count, trap_count);
                $display("PASS tb_picorv32_retirement retired=%0d result=%0d", retire_count, result_value);
                $finish;
            end
        end
        $fatal(1, "timeout waiting for PicoRV32 trap");
    end
endmodule
