module divider import constants::*; (
    input logic clk,
    input logic rst,

    input alu_op_enum alu_op,
    input logic [31:0] dividend,
    input logic [31:0] divisor,

    output logic stall,
    output logic [31:0] result
);

    logic busy;
    logic [5:0] count;
    logic [31:0] quotient;
    logic [31:0] remainder;
    logic [31:0] divisor_value;
    logic divisor_sign;
    logic negate_quotient;
    logic negate_remainder;

    wire is_divide = (alu_op == ALU_DIV) || (alu_op == ALU_DIVU) || (alu_op == ALU_REM) || (alu_op == ALU_REMU);
    wire is_signed = (alu_op == ALU_DIV) || (alu_op == ALU_REM);
    wire is_remainder = (alu_op == ALU_REM) || (alu_op == ALU_REMU);
    wire dividend_negative = is_signed && dividend[31];
    wire divisor_negative = is_signed && divisor[31];
    wire divide_by_zero = (divisor == 32'b0);
    wire [31:0] negate_input = busy ? (is_remainder ? remainder : quotient) : dividend;
    wire [31:0] negated = -negate_input;
    wire [32:0] difference = {remainder, quotient[31]} + (divisor_sign ? {1'b1, divisor_value} : ~{1'b0, divisor_value}) + {32'b0, !divisor_sign};

    assign stall = is_divide && (busy ? (count != 6'd0) : !divide_by_zero);

    always_comb begin
        if (!busy)
            result = is_remainder ? dividend : 32'hFFFFFFFF;
        else if (is_remainder ? negate_remainder : negate_quotient)
            result = negated;
        else
            result = is_remainder ? remainder : quotient;
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            busy <= 1'b0;
        end
        else if (!busy) begin
            if (is_divide && !divide_by_zero) begin
                busy <= 1'b1;
                count <= 6'd32;
                quotient <= dividend_negative ? negated : dividend;
                remainder <= 32'b0;
                divisor_value <= divisor;
                divisor_sign <= divisor_negative;
                negate_quotient <= dividend_negative ^ divisor_negative;
                negate_remainder <= dividend_negative;
            end
        end
        else if (count != 6'd0) begin
            count <= count - 6'd1;
            if (!difference[32]) begin
                remainder <= difference[31:0];
                quotient <= {quotient[30:0], 1'b1};
            end
            else begin
                remainder <= {remainder[30:0], quotient[31]};
                quotient <= {quotient[30:0], 1'b0};
            end
        end
        else begin
            busy <= 1'b0;
        end
    end

endmodule
