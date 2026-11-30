module fp_multiplier(
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    output [7:0] fp_result,
    output       overflow
);

wire sign_a, sign_b;
wire [2:0] exp_a, exp_b;
wire [4:0] mant_a, mant_b;
wire zero_a, zero_b;

fp_extract ext_a (
    .fp(fp_a), .sign(sign_a),
    .exponent(exp_a), .mantissa(mant_a), .is_zero(zero_a)
);

fp_extract ext_b (
    .fp(fp_b), .sign(sign_b),
    .exponent(exp_b), .mantissa(mant_b), .is_zero(zero_b)
);

wire result_sign = sign_a ^ sign_b;
wire [9:0] product = mant_a * mant_b;

// product[9]=1 means result >= 2.0, needs right shift and exponent +1
wire prod_shift = product[9];

wire [3:0] exp_sum = {1'b0, exp_a} + {1'b0, exp_b};
wire [3:0] exp_adjusted = exp_sum + {3'b0, prod_shift};
// result exponent = exp_adjusted - bias, valid when in [1,7]
wire [3:0] exp_result = exp_adjusted - 4'd3;

reg [4:0] norm_mant;
reg [2:0] norm_exp;
reg       ovf;

always @(*) begin
    ovf       = 1'b0;
    norm_mant = 5'b00000;
    norm_exp  = 3'b000;

    if (zero_a || zero_b) begin
        // any operand zero → result zero
    end
    else if (exp_adjusted > 4'd10) begin
        ovf       = 1'b1;
        norm_mant = 5'b11111;
        norm_exp  = 3'b111;
    end
    else if (exp_adjusted < 4'd4) begin
        // underflow: flush to zero
    end
    else begin
        norm_exp  = exp_result[2:0];
        norm_mant = prod_shift ? product[9:5] : product[8:4];
    end
end

wire final_sign = (zero_a || zero_b) ? 1'b0 : result_sign;

fp_assemble asm (
    .sign(final_sign), .exponent(norm_exp),
    .mantissa(norm_mant), .fp(fp_result)
);

assign overflow = ovf;

endmodule
