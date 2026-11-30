module fp_exp_compare(
    input  [2:0] exp_a,
    input  [2:0] exp_b,
    output [2:0] exp_diff,
    output       a_larger,
    output [2:0] larger_exp
);

assign a_larger   = (exp_a >= exp_b);
assign exp_diff   = a_larger ? (exp_a - exp_b) : (exp_b - exp_a);
assign larger_exp = a_larger ? exp_a : exp_b;

endmodule
