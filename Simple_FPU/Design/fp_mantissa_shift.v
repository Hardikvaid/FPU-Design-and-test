module fp_mantissa_shift(
    input  [4:0] mantissa,
    input  [2:0] shift_amount,
    output [4:0] shifted
);

assign shifted = mantissa >> shift_amount;

endmodule
