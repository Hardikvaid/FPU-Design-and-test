module fp_compare(
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    output       gt,
    output       lt,
    output       eq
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

reg gt_r, lt_r, eq_r;

always @(*) begin
    gt_r = 0; lt_r = 0; eq_r = 0;

    if (zero_a && zero_b) begin
        eq_r = 1;
    end
    else if (zero_a) begin
        if (sign_b) gt_r = 1;  // B negative, 0 > B
        else        lt_r = 1;  // B positive, 0 < B
    end
    else if (zero_b) begin
        if (sign_a) lt_r = 1;  // A negative, A < 0
        else        gt_r = 1;  // A positive, A > 0
    end
    else if (sign_a != sign_b) begin
        if (sign_a) lt_r = 1;  // A negative, B positive
        else        gt_r = 1;  // A positive, B negative
    end
    else begin
        // same sign: compare magnitude, reversed for negatives
        if (exp_a > exp_b)
            begin if (sign_a) lt_r = 1; else gt_r = 1; end
        else if (exp_a < exp_b)
            begin if (sign_a) gt_r = 1; else lt_r = 1; end
        else if (mant_a > mant_b)
            begin if (sign_a) lt_r = 1; else gt_r = 1; end
        else if (mant_a < mant_b)
            begin if (sign_a) gt_r = 1; else lt_r = 1; end
        else
            eq_r = 1;
    end
end

assign gt = gt_r;
assign lt = lt_r;
assign eq = eq_r;

endmodule
