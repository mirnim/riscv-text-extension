module alu import constants::*; (
    input alu_op_enum alu_op,
    input logic [31:0] input1,
    input logic [31:0] input2,

    output logic [31:0] result
);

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
        // ALU_ANDN: result = input1 & ~input2;
        // ALU_ORN: result = input1 | ~input2;
        // ALU_XNOR: result = ~(input1 ^ input2);
        // ALU_SH1ADD: result = (input1 << 1) + input2;
        // ALU_SH2ADD: result = (input1 << 2) + input2;
        // ALU_SH3ADD: result = (input1 << 3) + input2;
        // ALU_CLZ: begin
        //     result = 32;
        //     for (i = 31; i >= 0; i = i-1) begin
        //         if (input1[i]) begin
        //             result = 32-i;
        //             break;
        //         end
        //     end
        // end
        // ALU_CTZ: begin
        //     for (i = 0; i < 32; i = i+1) begin
        //         if (input1[i]) begin
        //             result = i;
        //             break;
        //         end
        //     end
        // end
        // ALU_CPOP: begin
        //     for (i = 0; i < 32; i = i+1) begin
        //         if (input1[i]) begin
        //             result = result + 1;
        //         end
        //     end
        // end
        ALU_MUL: result = input1 * input2;
        ALU_TCOR: begin
            for (int i = 0; i < 4; i++) begin
                result[i] = (((input2[15:8] >= 8'(input1 >> (i*8))) && (input2[7:0] <= 8'(input1 >> (i*8)))) || (input2[31:24] == 8'(input1 >> (i*8))) || (input2[23:16] == 8'(input1 >> (i*8))));
            end
        end
        ALU_TCORL: begin
            for (int i = 0; i < 4; i++) begin
                result[i*8 +: 8] = {8{(((input2[15:8] >= 8'(input1 >> (i*8))) && (input2[7:0] <= 8'(input1 >> (i*8)))) || (input2[31:24] == 8'(input1 >> (i*8))) || (input2[23:16] == 8'(input1 >> (i*8))))}};
            end
        end
        ALU_PACK_6: result = {8'b0, input1[17:16], input1[29:24], input1[11:8], input1[21:18], input1[5:0], input1[13:12]};
        ALU_PACK_4: result = {16'b0, input1[3:0], input1[11:8], input1[19:16], input1[27:24]};
        ALU_MAC10: result = 32'(input1 * 10) + 32'(input2[3:0]);
        // ALU_SEXT_H: result = {{16{input1[15]}}, input1[15:0]};
        ALU_ORC_B: result = {{8{|input1[31:24]}}, {8{|input1[23:16]}}, {8{|input1[15:8]}}, {8{|input1[7:0]}}};
        default: ;
        endcase
    end
endmodule
