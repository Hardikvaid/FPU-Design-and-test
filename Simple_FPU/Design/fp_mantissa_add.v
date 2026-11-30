module fp_mantissa_add(
    input  [4:0] mant_large,
    input  [4:0] mant_small,
    input        sign_large,
    input        sign_small,
    output [5:0] result,
    output       result_sign
);

wire same_sign = (sign_large == sign_small);
wire large_ge_small = (mant_large >= mant_small);

wire [5:0] sum     = {1'b0, mant_large} + {1'b0, mant_small};
wire [5:0] diff_ls = {1'b0, mant_large} - {1'b0, mant_small};
wire [5:0] diff_sl = {1'b0, mant_small} - {1'b0, mant_large};

assign result = same_sign ? sum :
                large_ge_small ? diff_ls : diff_sl;

assign result_sign = same_sign ? sign_large :
                     large_ge_small ? sign_large : sign_small;

endmodule
