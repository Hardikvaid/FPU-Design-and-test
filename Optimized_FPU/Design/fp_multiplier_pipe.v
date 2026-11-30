module fp_multiplier_pipe(
    input        clk,
    input        rst,
    input        enable,
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    output reg [7:0] fp_result,
    output reg       overflow,
    output reg       result_valid
);

// ==================== STAGE 1: Extract + Multiply + Add Exponents ====================
wire       s0_sign_a  = fp_a[7];
wire       s0_sign_b  = fp_b[7];
wire [2:0] s0_exp_a   = fp_a[6:4];
wire [2:0] s0_exp_b   = fp_b[6:4];
wire [4:0] s0_mant_a  = (s0_exp_a == 0) ? {1'b0, fp_a[3:0]} : {1'b1, fp_a[3:0]};
wire [4:0] s0_mant_b  = (s0_exp_b == 0) ? {1'b0, fp_b[3:0]} : {1'b1, fp_b[3:0]};
wire       s0_zero_a  = (fp_a[6:0] == 7'b0);
wire       s0_zero_b  = (fp_b[6:0] == 7'b0);

wire       s0_res_sign    = s0_sign_a ^ s0_sign_b;
wire [9:0] s0_product     = s0_mant_a * s0_mant_b;
wire       s0_prod_shift  = s0_product[9];
wire [3:0] s0_exp_sum     = {1'b0, s0_exp_a} + {1'b0, s0_exp_b};
wire [3:0] s0_exp_adj     = s0_exp_sum + {3'b0, s0_prod_shift};
wire       s0_either_zero = s0_zero_a | s0_zero_b;

// Pipeline registers after stage 1
reg        s1_res_sign;
reg [9:0]  s1_product;
reg        s1_prod_shift;
reg [3:0]  s1_exp_adj;
reg        s1_either_zero;
reg        s1_valid;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        s1_valid <= 0;
    end else begin
        s1_res_sign    <= s0_res_sign;
        s1_product     <= s0_product;
        s1_prod_shift  <= s0_prod_shift;
        s1_exp_adj     <= s0_exp_adj;
        s1_either_zero <= s0_either_zero;
        s1_valid       <= enable;
    end
end

// ==================== STAGE 2: Normalize + Assemble ====================
wire [3:0] s1_exp_result = s1_exp_adj - 4'd3;

reg [4:0] norm_mant;
reg [2:0] norm_exp;
reg       ovf;

always @(*) begin
    ovf       = 1'b0;
    norm_mant = 5'b0;
    norm_exp  = 3'b0;

    if (s1_either_zero) begin
        // zero
    end
    else if (s1_exp_adj > 4'd10) begin
        ovf       = 1'b1;
        norm_mant = 5'b11111;
        norm_exp  = 3'b111;
    end
    else if (s1_exp_adj < 4'd4) begin
        // underflow: flush to zero
    end
    else begin
        norm_exp  = s1_exp_result[2:0];
        norm_mant = s1_prod_shift ? s1_product[9:5] : s1_product[8:4];
    end
end

wire       final_sign = s1_either_zero ? 1'b0 : s1_res_sign;
wire [7:0] assembled  = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                          ? {final_sign, 7'b0}
                          : {final_sign, norm_exp, norm_mant[3:0]};

// Output pipeline registers
always @(posedge clk or posedge rst) begin
    if (rst) begin
        fp_result    <= 8'b0;
        overflow     <= 1'b0;
        result_valid <= 1'b0;
    end else begin
        fp_result    <= assembled;
        overflow     <= ovf;
        result_valid <= s1_valid;
    end
end

endmodule
