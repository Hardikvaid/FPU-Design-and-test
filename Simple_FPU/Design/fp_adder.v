module fp_adder(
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

wire [2:0] exp_diff, larger_exp;
wire a_larger;

fp_exp_compare cmp (
    .exp_a(exp_a), .exp_b(exp_b),
    .exp_diff(exp_diff), .a_larger(a_larger), .larger_exp(larger_exp)
);

wire [4:0] smaller_mant = a_larger ? mant_b : mant_a;
wire [4:0] shifted_mant;

fp_mantissa_shift shifter (
    .mantissa(smaller_mant), .shift_amount(exp_diff), .shifted(shifted_mant)
);

wire [4:0] mant_large = a_larger ? mant_a : mant_b;
wire       sign_large = a_larger ? sign_a : sign_b;
wire       sign_small = a_larger ? sign_b : sign_a;

wire [5:0] add_result;
wire       result_sign;

fp_mantissa_add adder (
    .mant_large(mant_large), .mant_small(shifted_mant),
    .sign_large(sign_large), .sign_small(sign_small),
    .result(add_result), .result_sign(result_sign)
);

wire [4:0] norm_mant;
wire [2:0] norm_exp;

fp_normalize norm (
    .mantissa(add_result), .exponent(larger_exp),
    .norm_mantissa(norm_mant), .norm_exponent(norm_exp),
    .overflow(overflow)
);

fp_assemble asm (
    .sign(result_sign), .exponent(norm_exp),
    .mantissa(norm_mant), .fp(fp_result)
);

endmodule
