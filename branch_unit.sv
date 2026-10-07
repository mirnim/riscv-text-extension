module branch_unit import constants::*; (
    input branch_type_enum branch_type,
    input logic [31:0] pc,
    input logic [31:0] rs1_data,
    input logic [31:0] rs2_data,
    input logic [31:0] imm,

    output logic take_branch,
    output logic [31:0] branch_target
);

    logic eq, lt, ltu;
    assign eq = (rs1_data == rs2_data);
    assign lt = ($signed(rs1_data) < $signed(rs2_data));
    assign ltu = (rs1_data < rs2_data);

    always_comb begin
        take_branch = 1'b0;
        branch_target = pc + imm;
        case (branch_type)
            BRANCH_NONE: ;
            BRANCH_BEQ: take_branch = eq;
            BRANCH_BNE: take_branch = !eq;
            BRANCH_BLT: take_branch = lt;
            BRANCH_BGE: take_branch = !lt;
            BRANCH_BLTU: take_branch = ltu;
            BRANCH_BGEU: take_branch = !ltu;
            BRANCH_JAL: take_branch = 1'b1;
            BRANCH_JALR: begin
                take_branch = 1'b1;
                branch_target = (rs1_data + imm) & 32'hFFFFFFFE;
            end
            default: ;
        endcase
    end

endmodule
