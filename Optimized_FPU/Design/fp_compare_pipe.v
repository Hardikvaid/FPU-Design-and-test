module fp_compare_pipe(
    input        clk,
    input        rst,
    input        enable,
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    output reg   gt,
    output reg   lt,
    output reg   eq,
    output reg   result_valid
);

// ==================== Combinational Compare ====================
wire       sign_a = fp_a[7];
wire       sign_b = fp_b[7];
wire [2:0] exp_a  = fp_a[6:4];
wire [2:0] exp_b  = fp_b[6:4];
wire [4:0] mant_a = (exp_a == 0) ? {1'b0, fp_a[3:0]} : {1'b1, fp_a[3:0]};
wire [4:0] mant_b = (exp_b == 0) ? {1'b0, fp_b[3:0]} : {1'b1, fp_b[3:0]};
wire       zero_a = (fp_a[6:0] == 7'b0);
wire       zero_b = (fp_b[6:0] == 7'b0);

reg gt_c, lt_c, eq_c;

always @(*) begin
    gt_c = 0; lt_c = 0; eq_c = 0;

    if (zero_a && zero_b)
        eq_c = 1;
    else if (zero_a) begin
        if (sign_b) gt_c = 1; else lt_c = 1;
    end
    else if (zero_b) begin
        if (sign_a) lt_c = 1; else gt_c = 1;
    end
    else if (sign_a != sign_b) begin
        if (sign_a) lt_c = 1; else gt_c = 1;
    end
    else begin
        if (exp_a > exp_b)
            begin if (sign_a) lt_c = 1; else gt_c = 1; end
        else if (exp_a < exp_b)
            begin if (sign_a) gt_c = 1; else lt_c = 1; end
        else if (mant_a > mant_b)
            begin if (sign_a) lt_c = 1; else gt_c = 1; end
        else if (mant_a < mant_b)
            begin if (sign_a) gt_c = 1; else lt_c = 1; end
        else
            eq_c = 1;
    end
end

// ==================== Registered Output (1 cycle latency) ====================
always @(posedge clk or posedge rst) begin
    if (rst) begin
        gt <= 0; lt <= 0; eq <= 0;
        result_valid <= 0;
    end else begin
        gt <= gt_c;
        lt <= lt_c;
        eq <= eq_c;
        result_valid <= enable;
    end
end

endmodule
