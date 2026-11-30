module fp_adder_pipe(
    input        clk,
    input        rst,
    input        enable,
    input  [7:0] fp_a,
    input  [7:0] fp_b,
    output reg [7:0] fp_result,
    output reg       overflow,
    output reg       result_valid
);

// ==================== STAGE 1: Extract + Compare ====================
// Combinational: pull fields from inputs and compare exponents
wire       s0_sign_a    = fp_a[7];
wire       s0_sign_b    = fp_b[7];
wire [2:0] s0_exp_a     = fp_a[6:4];
wire [2:0] s0_exp_b     = fp_b[6:4];
wire [4:0] s0_mant_a    = (s0_exp_a == 0) ? {1'b0, fp_a[3:0]} : {1'b1, fp_a[3:0]};
wire [4:0] s0_mant_b    = (s0_exp_b == 0) ? {1'b0, fp_b[3:0]} : {1'b1, fp_b[3:0]};
wire       s0_a_larger  = (s0_exp_a >= s0_exp_b);
wire [2:0] s0_exp_diff  = s0_a_larger ? (s0_exp_a - s0_exp_b) : (s0_exp_b - s0_exp_a);
wire [2:0] s0_larger_exp = s0_a_larger ? s0_exp_a : s0_exp_b;

// Pipeline registers after stage 1
reg        s1_sign_a, s1_sign_b;
reg [4:0]  s1_mant_a, s1_mant_b;
reg        s1_a_larger;
reg [2:0]  s1_exp_diff, s1_larger_exp;
reg        s1_valid;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        s1_valid <= 0;
    end else begin
        s1_sign_a     <= s0_sign_a;
        s1_sign_b     <= s0_sign_b;
        s1_mant_a     <= s0_mant_a;
        s1_mant_b     <= s0_mant_b;
        s1_a_larger   <= s0_a_larger;
        s1_exp_diff   <= s0_exp_diff;
        s1_larger_exp <= s0_larger_exp;
        s1_valid      <= enable;
    end
end

// ==================== STAGE 2: Shift + Add ====================
// Combinational: align mantissas and add/subtract
wire [4:0] s1_smaller  = s1_a_larger ? s1_mant_b : s1_mant_a;
wire [4:0] s1_shifted  = s1_smaller >> s1_exp_diff;
wire [4:0] s1_mant_lg  = s1_a_larger ? s1_mant_a : s1_mant_b;
wire       s1_sign_lg  = s1_a_larger ? s1_sign_a : s1_sign_b;
wire       s1_sign_sm  = s1_a_larger ? s1_sign_b : s1_sign_a;

wire       s1_same     = (s1_sign_lg == s1_sign_sm);
wire       s1_lg_ge    = (s1_mant_lg >= s1_shifted);
wire [5:0] s1_sum      = {1'b0, s1_mant_lg} + {1'b0, s1_shifted};
wire [5:0] s1_diff_ls  = {1'b0, s1_mant_lg} - {1'b0, s1_shifted};
wire [5:0] s1_diff_sl  = {1'b0, s1_shifted} - {1'b0, s1_mant_lg};

wire [5:0] s1_result   = s1_same ? s1_sum :
                          s1_lg_ge ? s1_diff_ls : s1_diff_sl;
wire       s1_res_sign = s1_same ? s1_sign_lg :
                          s1_lg_ge ? s1_sign_lg : s1_sign_sm;

// Pipeline registers after stage 2
reg [5:0]  s2_mantissa;
reg        s2_sign;
reg [2:0]  s2_exp;
reg        s2_valid;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        s2_valid <= 0;
    end else begin
        s2_mantissa <= s1_result;
        s2_sign     <= s1_res_sign;
        s2_exp      <= s1_larger_exp;
        s2_valid    <= s1_valid;
    end
end

// ==================== STAGE 3: Normalize (LZC) + Assemble ====================
wire [2:0] lz_count;
wire       all_zero;
fp_lzc lzc (.data(s2_mantissa), .count(lz_count), .all_zero(all_zero));

wire       is_carry   = (lz_count == 3'd0);
wire [2:0] left_shift = is_carry ? 3'd0 : (lz_count - 3'd1);
wire [5:0] shifted_up = s2_mantissa << left_shift;

reg [4:0] norm_mant;
reg [2:0] norm_exp;
reg       ovf;

always @(*) begin
    ovf       = 1'b0;
    norm_mant = 5'b0;
    norm_exp  = 3'b0;

    if (all_zero) begin
        // zero result
    end
    else if (is_carry) begin
        if (s2_exp == 3'b111) begin
            ovf       = 1'b1;
            norm_mant = 5'b11111;
            norm_exp  = 3'b111;
        end else begin
            norm_mant = s2_mantissa[5:1];
            norm_exp  = s2_exp + 3'd1;
        end
    end
    else if ({1'b0, s2_exp} > {1'b0, left_shift}) begin
        norm_mant = shifted_up[4:0];
        norm_exp  = s2_exp - left_shift;
    end
    // else: underflow, flush to zero (defaults)
end

wire [7:0] assembled = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                        ? {s2_sign, 7'b0}
                        : {s2_sign, norm_exp, norm_mant[3:0]};

// Output pipeline registers
always @(posedge clk or posedge rst) begin
    if (rst) begin
        fp_result    <= 8'b0;
        overflow     <= 1'b0;
        result_valid <= 1'b0;
    end else begin
        fp_result    <= assembled;
        overflow     <= ovf;
        result_valid <= s2_valid;
    end
end

endmodule
