`timescale 1ns/1ps
module tb_retire_classifier;
    import rvtrace_pkg::*;
    logic valid, trap;
    logic [31:0] pc, insn, next_pc;
    logic class_valid, taken, control;
    event_kind_t kind;
    int checks;

    retire_classifier dut (
        .retire_valid(valid), .retire_pc(pc), .retire_instruction(insn),
        .retire_next_pc(next_pc), .retire_trap(trap),
        .classification_valid(class_valid), .event_kind(kind),
        .branch_taken(taken), .is_control_flow(control)
    );

    task automatic check(input string name, input logic v, input logic [31:0] i,
                         input logic [31:0] p, input logic [31:0] n, input logic t,
                         input event_kind_t expected, input logic expected_taken);
        begin
            valid=v; insn=i; pc=p; next_pc=n; trap=t; #1;
            checks++;
            if (class_valid !== v || kind !== expected || taken !== expected_taken ||
                control !== (v && expected != EVENT_SEQUENTIAL)) begin
                $display("FAIL %s valid=%b kind=%0d taken=%b control=%b", name,
                         class_valid, kind, taken, control);
                $fatal(1);
            end
        end
    endtask

    initial begin
        checks = 0;
        check("invalid", 0, 32'h00000013, 32'h100, 32'h104, 0, EVENT_SEQUENTIAL, 0);
        check("addi", 1, 32'h00100093, 32'h100, 32'h104, 0, EVENT_SEQUENTIAL, 0);
        check("beq not taken", 1, 32'h00208063, 32'h100, 32'h104, 0, EVENT_BRANCH, 0);
        check("beq taken", 1, 32'h00208063, 32'h100, 32'h120, 0, EVENT_BRANCH, 1);
        check("bgeu taken", 1, 32'h0020f063, 32'h100, 32'h0f0, 0, EVENT_BRANCH, 1);
        check("illegal branch funct3", 1, 32'h00002063, 32'h100, 32'h120, 0, EVENT_SEQUENTIAL, 0);
        check("jal x0", 1, 32'h0000006f, 32'h100, 32'h140, 0, EVENT_DIRECT_JUMP, 0);
        check("jal x1 call", 1, 32'h000000ef, 32'h100, 32'h140, 0, EVENT_CALL, 0);
        check("jalr indirect", 1, 32'h00010067, 32'h100, 32'h200, 0, EVENT_INDIRECT_JUMP, 0);
        check("canonical return", 1, 32'h00008067, 32'h100, 32'h080, 0, EVENT_RETURN, 0);
        check("nonzero return immediate", 1, 32'h00408067, 32'h100, 32'h084, 0, EVENT_INDIRECT_JUMP, 0);
        check("malformed jalr", 1, 32'h00011067, 32'h100, 32'h200, 0, EVENT_SEQUENTIAL, 0);
        check("trap priority", 1, 32'h00000013, 32'h100, 32'h004, 1, EVENT_TRAP, 0);
        $display("PASS tb_retire_classifier (%0d checks)", checks);
        $finish;
    end
endmodule
