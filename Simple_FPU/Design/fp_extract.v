module fp_extract(
    input  [7:0] fp,
    output        sign,
    output [2:0]  exponent,
    output [4:0]  mantissa,
    output        is_zero
);

assign sign     = fp[7];
assign exponent = fp[6:4];

// implicit leading 1 for normalized numbers (exponent != 0)
assign mantissa = (fp[6:4] == 3'b000) ? {1'b0, fp[3:0]} : {1'b1, fp[3:0]};

assign is_zero  = (fp[6:0] == 7'b0000000);

endmodule
