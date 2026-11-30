module fp_normalize(
    input  [5:0] mantissa,
    input  [2:0] exponent,
    output reg [4:0] norm_mantissa,
    output reg [2:0] norm_exponent,
    output reg       overflow
);

always @(*) begin
    overflow      = 1'b0;
    norm_mantissa = 5'b00000;
    norm_exponent = 3'b000;

    if (mantissa == 6'b000000) begin
        norm_mantissa = 5'b00000;
        norm_exponent = 3'b000;
    end
    else if (mantissa[5]) begin
        // carry from addition: shift right 1, exp + 1
        if (exponent == 3'b111) begin
            overflow      = 1'b1;
            norm_mantissa = 5'b11111;
            norm_exponent = 3'b111;
        end else begin
            norm_mantissa = mantissa[5:1];
            norm_exponent = exponent + 1;
        end
    end
    else if (mantissa[4]) begin
        norm_mantissa = mantissa[4:0];
        norm_exponent = exponent;
    end
    else if (mantissa[3] && exponent >= 3'd2) begin
        norm_mantissa = {mantissa[3:0], 1'b0};
        norm_exponent = exponent - 1;
    end
    else if (mantissa[2] && exponent >= 3'd3) begin
        norm_mantissa = {mantissa[2:0], 2'b00};
        norm_exponent = exponent - 2;
    end
    else if (mantissa[1] && exponent >= 3'd4) begin
        norm_mantissa = {mantissa[1:0], 3'b000};
        norm_exponent = exponent - 3;
    end
    else if (mantissa[0] && exponent >= 3'd5) begin
        norm_mantissa = {mantissa[0], 4'b0000};
        norm_exponent = exponent - 4;
    end
    else begin
        // underflow: flush to zero
        norm_mantissa = 5'b00000;
        norm_exponent = 3'b000;
    end
end

endmodule
