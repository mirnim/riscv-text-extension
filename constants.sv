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

    parameter UART_CLK_HZ = 27_000_000,
              UART_BAUD = 1_000_000;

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
        ALU_SH1ADD,
        ALU_SH2ADD,
        ALU_SH3ADD,
        //ZBB extension
        ALU_ANDN,
        ALU_ORN,
        ALU_XNOR,
        ALU_CLZ,
        ALU_CTZ,
        ALU_CPOP,
        ALU_MAX,
        ALU_MAXU,
        ALU_MIN,
        ALU_MINU,
        ALU_SEXT_B,
        ALU_SEXT_H,
        ALU_ZEXT_H,
        ALU_ROL,
        ALU_ROR,
        ALU_ORC_B,
        ALU_REV8,
        //ZBS extension
        ALU_BCLR,
        ALU_BEXT,
        ALU_BINV,
        ALU_BSET,
        // M extension
        ALU_MUL,
        ALU_MULH,
        ALU_MULHSU,
        ALU_MULHU,
        ALU_DIV,
        ALU_DIVU,
        ALU_REM,
        ALU_REMU,
        // CUSTOM INSTRUCTIONS
        ALU_TCOR,
        ALU_TCORL,
        ALU_UTF8_SEQ
    } alu_op_enum;

    parameter bit ENABLE_MUL = 1,
              ENABLE_DIV = 1,
              ENABLE_ZBA = 1,
              ENABLE_ZBB = 1,
              ENABLE_ZBS = 1,
              ENABLE_CTZ = 1,
              ENABLE_CUSTOM = 1;

    function automatic logic alu_op_enabled(input alu_op_enum op);
        logic is_mul, is_div, is_zba, is_zbb, is_ctz, is_zbs, is_custom;
        is_mul = (op == ALU_MUL) || (op == ALU_MULH) || (op == ALU_MULHSU) || (op == ALU_MULHU);
        is_div = (op == ALU_DIV) || (op == ALU_DIVU) || (op == ALU_REM) || (op == ALU_REMU);
        is_zba = (op == ALU_SH1ADD) || (op == ALU_SH2ADD) || (op == ALU_SH3ADD);
        is_zbb = (op == ALU_ANDN) || (op == ALU_ORN) || (op == ALU_XNOR) || (op == ALU_CLZ) || (op == ALU_CPOP)
              || (op == ALU_MAX) || (op == ALU_MAXU) || (op == ALU_MIN) || (op == ALU_MINU)
              || (op == ALU_SEXT_B) || (op == ALU_SEXT_H) || (op == ALU_ZEXT_H)
              || (op == ALU_ROL) || (op == ALU_ROR) || (op == ALU_ORC_B) || (op == ALU_REV8);
        is_ctz = (op == ALU_CTZ);
        is_zbs = (op == ALU_BCLR) || (op == ALU_BEXT) || (op == ALU_BINV) || (op == ALU_BSET);
        is_custom = (op == ALU_TCOR) || (op == ALU_TCORL) || (op == ALU_UTF8_SEQ);
        alu_op_enabled = !((is_mul && !ENABLE_MUL) || (is_div && !ENABLE_DIV) || (is_zba && !ENABLE_ZBA)
                        || (is_zbb && !ENABLE_ZBB) || (is_ctz && !ENABLE_ZBB && !ENABLE_CTZ)
                        || (is_zbs && !ENABLE_ZBS) || (is_custom && !ENABLE_CUSTOM));
    endfunction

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
