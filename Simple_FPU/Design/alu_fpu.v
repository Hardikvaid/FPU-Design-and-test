module alu_fpu(
    input  [7:0] A,
    input  [7:0] B,
    input  [3:0] OP,
    output [7:0] Result,
    output       fp_gt,
    output       fp_lt,
    output       fp_eq,
    output       fp_overflow
);

// OP[3]: 0=Integer path, 1=Float path
// Integer: OP[2:0] selects ALU operation (8 ops)
// Float:   OP[1:0] selects FPU operation (add/sub/mul/cmp)

wire [7:0] int_result;
wire [7:0] fpu_result;

alu integer_alu (
    .A(A), .B(B),
    .OP(OP[2:0]), .Result(int_result)
);

fpu float_unit (
    .fp_a(A), .fp_b(B), .op(OP[1:0]),
    .fp_result(fpu_result),
    .gt(fp_gt), .lt(fp_lt), .eq(fp_eq),
    .overflow(fp_overflow)
);

assign Result = OP[3] ? fpu_result : int_result;

endmodule
