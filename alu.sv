module alu import constants::*; (
    input alu_op_enum alu_op,
    input logic [31:0] input1,
    input logic [31:0] input2,
    input logic [31:0] div_result,

    output logic [31:0] result
);
    //tcor prep
    logic tcor_wrap;
    logic [3:0] tcor_result;
    always_comb begin
        tcor_wrap = input2[7:0] > input2[15:8];
        for (int i = 0; i < 4; i++) begin
            tcor_result[i] = 
                (tcor_wrap
                ? ((input1[i*8 +: 8] >= input2[7:0]) || (input1[i*8 +: 8] <= input2[15:8]))
                : ((input1[i*8 +: 8] >= input2[7:0]) && (input1[i*8 +: 8] <= input2[15:8])))
                || (input1[i*8 +: 8] == input2[23:16])
                || (input1[i*8 +: 8] == input2[31:24]);
        end
    end

    //utf8 seq prep
    logic [3:0] utf8_result;
    wire [6:0][7:0] utf8_bytes = {input1, input2[31:8]};
    always_comb begin
        for (int k = 3; k < 7; k++) begin
            utf8_result[k-3] = 
                //continuation bytes
                (((utf8_bytes[k][7:6] == 2'b10)) != 
                    ((utf8_bytes[k-1][7:6] == 2'b11)
                    ||(utf8_bytes[k-2][7:5] == 3'b111)
                    ||(utf8_bytes[k-3][7:4] == 4'b1111)))
                //overlong/surrogate/max
                || (utf8_bytes[k-1] == 8'hE0 && utf8_bytes[k][7:5] != 3'b101)
                || (utf8_bytes[k-1] == 8'hED && utf8_bytes[k][7:5] != 3'b100)
                || (utf8_bytes[k-1] == 8'hF0 && utf8_bytes[k][7:4] == 4'b1000)
                || (utf8_bytes[k-1] == 8'hF4 && utf8_bytes[k][7:4] != 4'b1000);
        end
    end

    logic signed [32:0] mul_input1, mul_input2;
    logic signed [65:0] mul_result;
    always_comb begin
        mul_input1 = {(alu_op == ALU_MULH || alu_op == ALU_MULHSU) && input1[31], input1};
        mul_input2 = {(alu_op == ALU_MULH) && input2[31], input2};
        mul_result = mul_input1 * mul_input2;
    end

    logic [31:0] add_input1, add_input2;
    always_comb begin
        case (alu_op)
            ALU_SH1ADD: add_input1 = input1 << 1;
            ALU_SH2ADD: add_input1 = input1 << 2;
            ALU_SH3ADD: add_input1 = input1 << 3;
            default: add_input1 = input1;
        endcase
        add_input2 = (alu_op == ALU_SUB) ? ~input2 : input2;
    end
    wire [31:0] add_result = add_input1 + add_input2 + {31'b0, alu_op == ALU_SUB};

    wire compare_signed = (alu_op == ALU_SLT) || (alu_op == ALU_MIN) || (alu_op == ALU_MAX);
    wire less_than = $signed({compare_signed && input1[31], input1}) < $signed({compare_signed && input2[31], input2});

    wire [31:0] logic_input2 = ((alu_op == ALU_ANDN) || (alu_op == ALU_ORN) || (alu_op == ALU_XNOR)) ? ~input2 : input2;

    logic shift_left;
    logic [31:0] input1_reversed, shift_input, shift_fill, shift_output, shift_output_reversed, shift_result;
    always_comb begin
        shift_left = (alu_op == ALU_SLL) || (alu_op == ALU_ROL);
        for (int i = 0; i < 32; i++) input1_reversed[i] = input1[31 - i];
        shift_input = shift_left ? input1_reversed : input1;
        if (alu_op == ALU_SRA) shift_fill = {32{input1[31]}};
        else if ((alu_op == ALU_ROL) || (alu_op == ALU_ROR)) shift_fill = shift_input;
        else shift_fill = 32'b0;
        shift_output = 32'({shift_fill, shift_input} >> input2[4:0]);
        for (int i = 0; i < 32; i++) shift_output_reversed[i] = shift_output[31 - i];
        shift_result = shift_left ? shift_output_reversed : shift_output;
    end

    logic [31:0] count_input;
    logic [5:0] zero_count;
    always_comb begin
        for (int i = 0; i < 32; i++) count_input[i] = (alu_op == ALU_CLZ) ? input1[31 - i] : input1[i];
        zero_count = 6'd32;
        for (int i = 31; i >= 0; i--) if (count_input[i]) zero_count = 6'(i);
    end

    always_comb begin
        result = 32'b0;
        case (alu_op)
        ALU_NONE: ;
        ALU_ADD, ALU_SUB: result = add_result;
        ALU_AND, ALU_ANDN: result = input1 & logic_input2;
        ALU_OR, ALU_ORN: result = input1 | logic_input2;
        ALU_XOR, ALU_XNOR: result = input1 ^ logic_input2;
        ALU_SLL, ALU_SRL, ALU_SRA, ALU_ROL, ALU_ROR: result = shift_result;
        ALU_SLT, ALU_SLTU: result = {31'b0, less_than};
        //B
        ALU_SH1ADD, ALU_SH2ADD, ALU_SH3ADD: result = add_result;
        ALU_CLZ, ALU_CTZ: result = {26'b0, zero_count};
        ALU_CPOP: for (int i = 0; i < 32; i++) result = result + {31'b0, input1[i]};
        ALU_MAX, ALU_MAXU: result = less_than ? input2 : input1;
        ALU_MIN, ALU_MINU: result = less_than ? input1 : input2;
        ALU_SEXT_B: result = {{24{input1[7]}}, input1[7:0]};
        ALU_SEXT_H: result = {{16{input1[15]}}, input1[15:0]};
        ALU_ZEXT_H: result = {16'b0, input1[15:0]};
        ALU_ORC_B: result = {{8{|input1[31:24]}}, {8{|input1[23:16]}}, {8{|input1[15:8]}}, {8{|input1[7:0]}}};
        ALU_REV8: result = {input1[7:0], input1[15:8], input1[23:16], input1[31:24]};
        ALU_BCLR: result = input1 & ~(32'b1 << input2[4:0]);
        ALU_BEXT: result = {31'b0, shift_output[0]};
        ALU_BINV: result = input1 ^ (32'b1 << input2[4:0]);
        ALU_BSET: result = input1 | (32'b1 << input2[4:0]);
        //M
        ALU_MUL: result = mul_result[31:0];
        ALU_MULH, ALU_MULHSU, ALU_MULHU: result = mul_result[63:32];
        ALU_DIV, ALU_DIVU, ALU_REM, ALU_REMU: result = div_result;
        // //Custom
        ALU_TCOR: result = {28'b0, tcor_result};
        ALU_TCORL: for (int i = 0; i < 4; i++) begin
            result[i*8 +: 8] = {8{tcor_result[i]}};
        end
        ALU_PACK6: result = {8'b0, input1[17:16], input1[29:24], input1[11:8], input1[21:18], input1[5:0], input1[13:12]};
        ALU_UTF8_SEQ: result = {28'b0, utf8_result};
        default: ;
        endcase
    end
endmodule
