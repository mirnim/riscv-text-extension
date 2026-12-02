module instruction_decode import constants::*; ( 
    input logic [31:0] instruction,

    output logic reg_write,

    output load_type_enum load_type,
    output store_type_enum store_type,
    output writeback_type_enum writeback_type,
    output branch_type_enum branch_type,
    output alu_source1_enum alu_source1,
    output alu_source2_enum alu_source2,
    output alu_op_enum alu_op,
    output imm_type_enum imm_type,

    output logic [4:0] rd,
    output logic [4:0] rs1,
    output logic [4:0] rs2
); 
    
    wire [6:0] opcode = instruction[6:0];
    wire [2:0] funct3 = instruction[14:12];
    wire [6:0] funct7 = instruction[31:25];
    assign rd =  instruction[11:7];
    assign rs1 = instruction[19:15];
    assign rs2 = instruction[24:20];
    
    always_comb begin
        reg_write = 0;
        load_type = LOAD_NONE;
        store_type = STORE_NONE;
        writeback_type = WRITEBACK_NONE;
        branch_type = BRANCH_NONE;
        alu_source1 = INPUT1_REG;
        alu_source2 = INPUT2_REG;
        alu_op = ALU_ADD;
        imm_type = IMM_NONE;
        
        case (opcode)
            LOAD: begin
                reg_write = 1;
                writeback_type = WRITEBACK_MEM;
                alu_source1 = INPUT1_REG;
                alu_source2 = INPUT2_IMM;
                imm_type = IMM_I;
                case (funct3)
                    3'b000: load_type = LOAD_BYTE;
                    3'b001: load_type = LOAD_HALF;
                    3'b010: load_type = LOAD_WORD;
                    3'b100: load_type = LOAD_BYTE_U;
                    3'b101: load_type = LOAD_HALF_U;
                    default: ;
                endcase
            end
            STORE: begin
                alu_source1 = INPUT1_REG;
                alu_source2 = INPUT2_IMM;
                imm_type = IMM_S;
                case (funct3)
                    3'b000: store_type = STORE_BYTE;
                    3'b001: store_type = STORE_HALF;
                    3'b010: store_type = STORE_WORD;
                    default: ;
                endcase
            end
            R_TYPE: begin
                reg_write = 1;
                writeback_type = WRITEBACK_ALU;
                case (funct7)
                    7'b0000000: begin
                        case (funct3)
                            3'b000: alu_op = ALU_ADD;
                            3'b001: alu_op = ALU_SLL;
                            3'b010: alu_op = ALU_SLT;
                            3'b011: alu_op = ALU_SLTU;
                            3'b100: alu_op = ALU_XOR;
                            3'b101: alu_op = ALU_SRL;
                            3'b110: alu_op = ALU_OR;
                            3'b111: alu_op = ALU_AND;
                        endcase
                    end
                    7'b0100000: begin
                        case (funct3)
                            3'b000: alu_op = ALU_SUB;
                            3'b101: alu_op = ALU_SRA;
                            3'b100: alu_op = ALU_XNOR;
                            3'b110: alu_op = ALU_ORN;
                            3'b111: alu_op = ALU_ANDN;
                            default: ;
                        endcase
                    end
                    7'b0000001: begin
                        case (funct3)
                            3'b000: alu_op = ALU_MUL;
                            3'b001: alu_op = ALU_MULH;
                            3'b010: alu_op = ALU_MULHSU;
                            3'b011: alu_op = ALU_MULHU;
                            3'b100: alu_op = ALU_DIV;
                            3'b101: alu_op = ALU_DIVU;
                            3'b110: alu_op = ALU_REM;
                            3'b111: alu_op = ALU_REMU;
                        endcase
                    end
                    7'b0010000: begin
                        case (funct3)
                            3'b010: alu_op = ALU_SH1ADD;
                            3'b100: alu_op = ALU_SH2ADD;
                            3'b110: alu_op = ALU_SH3ADD;
                            default: ;
                        endcase
                    end
                    7'b0000101: begin
                        case (funct3)
                            3'b100: alu_op = ALU_MIN;
                            3'b101: alu_op = ALU_MINU;
                            3'b110: alu_op = ALU_MAX;
                            3'b111: alu_op = ALU_MAXU;
                            default: ;
                        endcase
                    end
                    7'b0000100: if (funct3 == 3'b100 && rs2 == 5'b00000) alu_op = ALU_ZEXT_H;
                    7'b0110000: begin
                        case (funct3)
                            3'b001: alu_op = ALU_ROL;
                            3'b101: alu_op = ALU_ROR;
                            default: ;
                        endcase
                    end
                    7'b0100100: begin
                        case (funct3)
                            3'b001: alu_op = ALU_BCLR;
                            3'b101: alu_op = ALU_BEXT;
                            default: ;
                        endcase
                    end
                    7'b0110100: if (funct3 == 3'b001) alu_op = ALU_BINV;
                    7'b0010100: if (funct3 == 3'b001) alu_op = ALU_BSET;
                    default: ;
                endcase
            end
            I_TYPE: begin
                reg_write = 1;
                writeback_type = WRITEBACK_ALU;
                alu_source1 = INPUT1_REG;
                alu_source2 = INPUT2_IMM;
                imm_type = IMM_I;
                case (funct3)
                    3'b000: alu_op = ALU_ADD;
                    3'b001: case (funct7)
                        7'b0000000: alu_op = ALU_SLL;
                        7'b0110000: case (rs2)
                            5'b00000: alu_op = ALU_CLZ;
                            5'b00001: alu_op = ALU_CTZ;
                            5'b00010: alu_op = ALU_CPOP;
                            5'b00100: alu_op = ALU_SEXT_B;
                            5'b00101: alu_op = ALU_SEXT_H;
                            default: ;
                        endcase
                        7'b0100100: alu_op = ALU_BCLR;
                        7'b0110100: alu_op = ALU_BINV;
                        7'b0010100: alu_op = ALU_BSET;
                        default: ;
                    endcase
                    3'b010: alu_op = ALU_SLT;
                    3'b011: alu_op = ALU_SLTU;
                    3'b100: alu_op = ALU_XOR;
                    3'b101: case (funct7)
                        7'b0000000: alu_op = ALU_SRL;
                        7'b0100000: alu_op = ALU_SRA;
                        7'b0110000: alu_op = ALU_ROR;
                        7'b0100100: alu_op = ALU_BEXT;
                        7'b0010100: if (rs2 == 5'b00111) alu_op = ALU_ORC_B;
                        7'b0110100: if (rs2 == 5'b11000) alu_op = ALU_REV8;
                        default: ;
                    endcase
                    3'b110: alu_op = ALU_OR;
                    3'b111: alu_op = ALU_AND;
                endcase
            end
            BRANCH: begin
                imm_type = IMM_B;
                alu_op = ALU_NONE;
                case (funct3)
                    3'b000: branch_type = BRANCH_BEQ;
                    3'b001: branch_type = BRANCH_BNE;
                    3'b100: branch_type = BRANCH_BLT;
                    3'b101: branch_type = BRANCH_BGE;
                    3'b110: branch_type = BRANCH_BLTU;
                    3'b111: branch_type = BRANCH_BGEU;
                    default: ;
                endcase
            end
            JALR: begin
                reg_write = 1;
                alu_op = ALU_NONE;
                branch_type = BRANCH_JALR;
                writeback_type = WRITEBACK_PC4;
                imm_type = IMM_I;
            end
            LUI: begin
                reg_write = 1;
                writeback_type = WRITEBACK_IMM;
                imm_type = IMM_U;
            end
            AUIPC: begin
                reg_write = 1;
                writeback_type = WRITEBACK_ALU;
                alu_source1 = INPUT1_PC;
                alu_source2 = INPUT2_IMM;
                imm_type = IMM_U;
            end
            JAL: begin
                reg_write = 1;
                alu_op = ALU_NONE;
                branch_type = BRANCH_JAL;
                writeback_type = WRITEBACK_PC4;
                imm_type = IMM_J;
            end
            CUSTOM_0: begin
                reg_write = 1;
                writeback_type = WRITEBACK_ALU;
                case (funct7)
                    7'b0000000: begin
                        case (funct3)
                            3'b000: alu_op = ALU_TCOR;
                            3'b001: alu_op = ALU_TCORL;
                            3'b010: alu_op = ALU_UTF8_SEQ;
                            default:;
                        endcase
                    end
                    default:;
                endcase
            end
            default: ;
        endcase

        if (!alu_op_enabled(alu_op)) begin
            reg_write = 0;
            writeback_type = WRITEBACK_NONE;
            alu_op = ALU_NONE;
        end
    end
endmodule
