package constants;
    parameter LOAD = 7'b0000011, 
               STORE = 7'b0100011,
               R_TYPE = 7'b0110011,
               I_TYPE = 7'b0010011,
               BRANCH = 7'b1100011,
               JALR = 7'b1100111, //jump & link (register + offset)
               LUI = 7'b0110111, //load upper immediate
               AUIPC = 7'b0010111, //add upper immediate to PC
               JAL = 7'b1101111, //jump & link (immediate)
               CUSTOM_0 = 7'b0001011;

    typedef enum logic [2:0] {
        WRITEBACK_NONE,
        WRITEBACK_ALU,
        WRITEBACK_MEM,
        WRITEBACK_PC4,
        WRITEBACK_IMM
    } writeback_type_enum;

    typedef enum logic [2:0] {
        LOAD_NONE,
        LOAD_BYTE,
        LOAD_HALF,
        LOAD_WORD,
        LOAD_BYTE_U,
        LOAD_HALF_U
    } load_type_enum;

    typedef enum logic [1:0] {
        STORE_NONE,
        STORE_BYTE,
        STORE_HALF,
        STORE_WORD
    } store_type_enum;

    typedef enum logic [3:0] {
        BRANCH_NONE = 4'b0000,
        BRANCH_JAL  = 4'b0001,
        BRANCH_JALR = 4'b0011,
        BRANCH_BEQ  = 4'b1000,
        BRANCH_BNE  = 4'b1001,
        BRANCH_BLT  = 4'b1100,
        BRANCH_BGE  = 4'b1101,
        BRANCH_BLTU = 4'b1110,
        BRANCH_BGEU = 4'b1111
    } branch_type_enum;
    
    typedef enum logic [0:0] {
        INPUT1_REG,
        INPUT1_PC
    } alu_source1_enum;

    typedef enum logic [0:0] {
        INPUT2_REG,
        INPUT2_IMM
    } alu_source2_enum;

    typedef enum logic [5:0] {
        ALU_NONE,
        ALU_ADD,
        ALU_SUB,
        ALU_AND,
        ALU_OR,
        ALU_XOR,
        ALU_SLL, //Shift left logical
        ALU_SRL, //Shift right logical
        ALU_SRA, //Shift right arithmetic (keeps sign bit)
        ALU_SLT, //Set less than (1 if A<B else 0)
        ALU_SLTU, //SLT but with unsigned
        //ZBA extension
        // ALU_SH1ADD,
        // ALU_SH2ADD,
        // ALU_SH3ADD,
        //ZBB extension
        // ALU_ANDN,
        // ALU_ORN,
        // ALU_XNOR,
        //ALU_CLZ,
        ALU_CTZ,
        // ALU_CPOP,
        // ALU_MAX,
        // ALU_MAXU,
        // ALU_MIN,
        // ALU_MINU,
        // ALU_SEXT_B,
        // ALU_SEXT_H,
        // ALU_ZEXT_H,
        // ALU_ROL,
        // ALU_ROR,
        // ALU_RORI,
        ALU_ORC_B,
        // ALU_REV8,
        //ZBS extension
        // ALU_BCLR,
        // ALU_BCLRI,
        // ALU_BEXT,
        // ALU_BEXTI,
        // ALU_BINV,
        // ALU_BINVI,
        // ALU_BSET,
        // ALU_BSETI,
        // M extension
        ALU_MUL,
        // CUSTOM INSTRUCTIONS
        ALU_TCOR,
        ALU_TCORL,
        ALU_PACK_6,
        ALU_PACK_4,
        ALU_MAC10
    } alu_op_enum;

    typedef enum logic [2:0] {
        IMM_NONE,
        IMM_I,
        IMM_S,
        IMM_B,
        IMM_U,
        IMM_J
    } imm_type_enum;

    typedef enum logic [1:0] {
        FORWARD_NONE,
        FORWARD_EX_MEM,
        FORWARD_MEM_WB
    } forward_type_enum;
    
endpackage
