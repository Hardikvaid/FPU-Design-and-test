// casez-based leading-zero counter — synthesizes to flat parallel mux, not priority chain
module fp_lzc(
    input  [5:0] data,
    output reg [2:0] count,
    output       all_zero
);

assign all_zero = (data == 6'b000000);

always @(*) begin
    casez (data)
        6'b1?????: count = 3'd0;
        6'b01????: count = 3'd1;
        6'b001???: count = 3'd2;
        6'b0001??: count = 3'd3;
        6'b00001?: count = 3'd4;
        6'b000001: count = 3'd5;
        default:   count = 3'd0;
    endcase
end

endmodule
