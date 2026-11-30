module fp_assemble(
    input        sign,
    input  [2:0] exponent,
    input  [4:0] mantissa,
    output [7:0] fp
);

// drop the implicit leading 1 (mantissa[4]) when packing
assign fp = (exponent == 3'b000 && mantissa[3:0] == 4'b0000)
            ? {sign, 7'b0000000}
            : {sign, exponent, mantissa[3:0]};

endmodule
