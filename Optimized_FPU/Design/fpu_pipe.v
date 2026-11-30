module fpu_pipe(
    input        clk,
    input        rst,
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    input  [1:0] op,
    output [7:0] fp_result,
    output       gt, lt, eq,
    output       overflow,
    output       result_valid,
    output       add_valid,
    output       mul_valid,
    output       cmp_valid
);

// Clock gating: only the selected unit processes data
wire en_add = (op == 2'b00) || (op == 2'b01);
wire en_mul = (op == 2'b10);
wire en_cmp = (op == 2'b11);

// Subtract: flip B's sign, reuse adder
wire [7:0] fp_b_eff = (op == 2'b01) ? {~fp_b[7], fp_b[6:0]} : fp_b;

// Pipelined Adder — 3-cycle latency
wire [7:0] add_result;
wire       add_ovf;

fp_adder_pipe adder (
    .clk(clk), .rst(rst), .enable(en_add),
    .fp_a(fp_a), .fp_b(fp_b_eff),
    .fp_result(add_result), .overflow(add_ovf),
    .result_valid(add_valid)
);

// Pipelined Multiplier — 2-cycle latency
wire [7:0] mul_result;
wire       mul_ovf;

fp_multiplier_pipe multiplier (
    .clk(clk), .rst(rst), .enable(en_mul),
    .fp_a(fp_a), .fp_b(fp_b),
    .fp_result(mul_result), .overflow(mul_ovf),
    .result_valid(mul_valid)
);

// Pipelined Comparator — 1-cycle latency
fp_compare_pipe comparator (
    .clk(clk), .rst(rst), .enable(en_cmp),
    .fp_a(fp_a), .fp_b(fp_b),
    .gt(gt), .lt(lt), .eq(eq),
    .result_valid(cmp_valid)
);

// Output: select whichever unit has valid output
assign fp_result   = add_valid ? add_result :
                     mul_valid ? mul_result : 8'b0;
assign overflow    = add_valid ? add_ovf :
                     mul_valid ? mul_ovf : 1'b0;
assign result_valid = add_valid | mul_valid | cmp_valid;

endmodule
