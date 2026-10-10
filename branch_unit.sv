module branch_unit import constants::*; (
    input branch_type_enum branch_type,
    input logic [31:0] pc,
    input logic [31:0] rs1_data,
    input logic [31:0] rs2_data,
    input logic [31:0] imm,

    output logic take_branch,
    output logic [31:0] branch_target
);

    logic is_cond   =  branch_type[3];
    logic is_jump   = !is_cond & branch_type[0];
    logic is_jalr   = !is_cond & branch_type[1];
    logic use_lt    =  branch_type[2];    // BLT/BGE/BLTU/BGEU
    logic is_signed = !branch_type[1];    // BLT/BGE
    logic invert    =  branch_type[0];    // BNE/BGE/BGEU

    logic eq = (rs1_data == rs2_data);
    logic lt = {rs1_data[31] ^ is_signed, rs1_data[30:0]}
            < {rs2_data[31] ^ is_signed, rs2_data[30:0]};

    assign take_branch   = is_jump | (is_cond & ((use_lt ? lt : eq) ^ invert));
    assign branch_target = is_jalr ? (rs1_data + imm) & 32'hFFFFFFFE : pc + imm;

endmodule
