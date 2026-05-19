`timescale 1ns/1ps
module retire_classifier (
    input  logic                    retire_valid,
    input  logic [31:0]             retire_pc,
    input  logic [31:0]             retire_instruction,
    input  logic [31:0]             retire_next_pc,
    input  logic                    retire_trap,
    output logic                    classification_valid,
    output rvtrace_pkg::event_kind_t event_kind,
    output logic                    branch_taken,
    output logic                    is_control_flow
);
    import rvtrace_pkg::*;

    logic [6:0] opcode;
    logic [2:0] funct3;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [11:0] immediate_i;
    logic legal_branch_funct3;

    always_comb begin
        opcode     = retire_instruction[6:0];
        rd         = retire_instruction[11:7];
        funct3     = retire_instruction[14:12];
        rs1        = retire_instruction[19:15];
        immediate_i = retire_instruction[31:20];

        legal_branch_funct3 = (funct3 == 3'b000) || (funct3 == 3'b001) ||
                              (funct3 == 3'b100) || (funct3 == 3'b101) ||
                              (funct3 == 3'b110) || (funct3 == 3'b111);

        classification_valid = retire_valid;
        event_kind            = EVENT_SEQUENTIAL;
        branch_taken          = 1'b0;

        if (retire_valid) begin
            if (retire_trap) begin
                event_kind = EVENT_TRAP;
            end else begin
                case (opcode)
                    7'b1100011: begin
                        if (legal_branch_funct3) begin
                            event_kind   = EVENT_BRANCH;
                            branch_taken = (retire_next_pc != (retire_pc + 32'd4));
                        end
                    end
                    7'b1101111: begin
                        if (rd == 5'd1)
                            event_kind = EVENT_CALL;
                        else
                            event_kind = EVENT_DIRECT_JUMP;
                    end
                    7'b1100111: begin
                        if (funct3 == 3'b000) begin
                            if ((rd == 5'd0) && (rs1 == 5'd1) && (immediate_i == 12'd0))
                                event_kind = EVENT_RETURN;
                            else
                                event_kind = EVENT_INDIRECT_JUMP;
                        end
                    end
                    default: event_kind = EVENT_SEQUENTIAL;
                endcase
            end
        end

        is_control_flow = classification_valid && (event_kind != EVENT_SEQUENTIAL);
    end
endmodule
