module fpu(
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    input  [1:0] op,
    output [7:0] fp_result,
    output       gt,
    output       lt,
    output       eq,
    output       overflow
);

// op=01 (subtract): flip B's sign, then add
wire [7:0] fp_b_eff = (op == 2'b01) ? {~fp_b[7], fp_b[6:0]} : fp_b;

wire [7:0] add_result;
wire       add_overflow;

fp_adder adder (
    .fp_a(fp_a), .fp_b(fp_b_eff),
    .fp_result(add_result), .overflow(add_overflow)
);

wire [7:0] mul_result;
wire       mul_overflow;

fp_multiplier multiplier (
    .fp_a(fp_a), .fp_b(fp_b),
    .fp_result(mul_result), .overflow(mul_overflow)
);

fp_compare comparator (
    .fp_a(fp_a), .fp_b(fp_b),
    .gt(gt), .lt(lt), .eq(eq)
);

reg [7:0] result_mux;
reg       ovf_mux;

always @(*) begin
    case (op)
        2'b00: begin result_mux = add_result; ovf_mux = add_overflow; end
        2'b01: begin result_mux = add_result; ovf_mux = add_overflow; end
        2'b10: begin result_mux = mul_result; ovf_mux = mul_overflow; end
        2'b11: begin result_mux = 8'b0;       ovf_mux = 1'b0;        end
    endcase
end

assign fp_result = result_mux;
assign overflow  = ovf_mux;

endmodule
