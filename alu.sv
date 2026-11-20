module alu import constants::*; (
    input alu_op_enum alu_op,
    input logic [31:0] input1,
    input logic [31:0] input2,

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

    //utf8 val prep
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

    always_comb begin
        result = 32'b0;
        case (alu_op)
        ALU_NONE: ;
        ALU_ADD: result = input1 + input2;
        ALU_SUB: result = input1 - input2;
        ALU_AND: result = input1 & input2;
        ALU_OR: result = input1 | input2;
        ALU_XOR: result = input1 ^ input2;
        ALU_SLL: result = input1 << input2[4:0];
        ALU_SRL: result = input1 >> input2[4:0];
        ALU_SRA: result = $signed(input1) >>> input2[4:0];
        ALU_SLT: result = ($signed(input1) < $signed(input2)) ? 32'b1 : 32'b0;
        ALU_SLTU: result = (input1 < input2) ? 32'b1 : 32'b0;
        //B
        ALU_CTZ: begin
            result = 32;
            for (int i = 31; i >= 0; i--) if (input1[i]) result = i;
        end
        ALU_ORC_B: result = {{8{|input1[31:24]}}, {8{|input1[23:16]}}, {8{|input1[15:8]}}, {8{|input1[7:0]}}};
        //M
        ALU_MUL: result = input1 * input2;
        //Custom
        ALU_TCOR: result = {28'b0, tcor_result};
        ALU_TCORL: for (int i = 0; i < 4; i++) begin
            result[i*8 +: 8] = {8{tcor_result[i]}};
        end
        ALU_PACK_6: result = {8'b0, input1[17:16], input1[29:24], input1[11:8], input1[21:18], input1[5:0], input1[13:12]};
        ALU_UTF8_SEQ: result = {28'b0, utf8_result};
        default: ;
        endcase
    end
endmodule
