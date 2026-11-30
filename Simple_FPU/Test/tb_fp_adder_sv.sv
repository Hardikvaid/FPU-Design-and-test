`timescale 1ns/1ps

module tb_fp_adder_sv;

    logic [7:0] fp_a;
    logic [7:0] fp_b;
    logic [7:0] fp_result;
    logic       overflow;

    int passed;
    int failed;

    fp_adder dut (
        .fp_a(fp_a),
        .fp_b(fp_b),
        .fp_result(fp_result),
        .overflow(overflow)
    );

    // Independent reference model: re-implements the same specified algorithm
    // (extract, compare, shift, add/sub, normalize, assemble) in one behavioral
    // function, written independently of the DUT's separate RTL modules.
    // Matching bit-for-bit here catches real coding bugs; unlike a "real math"
    // model, it also reproduces this format's intentional quirks: truncation
    // with no guard/round bits, and overflow flagged only on internal carry.
    task automatic model_fp_add(
        input  logic [7:0] fp_a,
        input  logic [7:0] fp_b,
        output logic [7:0] model_result,
        output logic       model_overflow
    );
        logic       sign_a, sign_b;
        logic [2:0] exp_a, exp_b;
        logic [4:0] mant_a, mant_b;

        logic       a_larger;
        logic [2:0] exp_diff, larger_exp;

        logic [4:0] mant_large, smaller_mant, shifted_mant;
        logic       sign_large, sign_small;

        logic       same_sign, lg_ge;
        logic [5:0] sum, diff_ls, diff_sl, add_result;
        logic       result_sign;

        logic [4:0] norm_mant;
        logic [2:0] norm_exp;

        sign_a = fp_a[7];
        sign_b = fp_b[7];
        exp_a  = fp_a[6:4];
        exp_b  = fp_b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, fp_a[3:0]} : {1'b1, fp_a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, fp_b[3:0]} : {1'b1, fp_b[3:0]};

        a_larger   = (exp_a >= exp_b);
        exp_diff   = a_larger ? (exp_a - exp_b) : (exp_b - exp_a);
        larger_exp = a_larger ? exp_a : exp_b;

        smaller_mant = a_larger ? mant_b : mant_a;
        shifted_mant = smaller_mant >> exp_diff;

        mant_large = a_larger ? mant_a : mant_b;
        sign_large = a_larger ? sign_a : sign_b;
        sign_small = a_larger ? sign_b : sign_a;

        same_sign = (sign_large == sign_small);
        lg_ge     = (mant_large >= shifted_mant);
        sum       = {1'b0, mant_large} + {1'b0, shifted_mant};
        diff_ls   = {1'b0, mant_large} - {1'b0, shifted_mant};
        diff_sl   = {1'b0, shifted_mant} - {1'b0, mant_large};

        add_result  = same_sign ? sum : (lg_ge ? diff_ls : diff_sl);
        result_sign = same_sign ? sign_large : (lg_ge ? sign_large : sign_small);

        model_overflow = 1'b0;
        norm_mant = 5'b0;
        norm_exp  = 3'b0;

        if (add_result == 6'b0) begin
            // zero result
        end else if (add_result[5]) begin
            if (larger_exp == 3'b111) begin
                model_overflow = 1'b1;
                norm_mant = 5'b11111;
                norm_exp  = 3'b111;
            end else begin
                norm_mant = add_result[5:1];
                norm_exp  = larger_exp + 3'd1;
            end
        end else if (add_result[4]) begin
            norm_mant = add_result[4:0];
            norm_exp  = larger_exp;
        end else if (add_result[3] && larger_exp >= 3'd2) begin
            norm_mant = {add_result[3:0], 1'b0};
            norm_exp  = larger_exp - 3'd1;
        end else if (add_result[2] && larger_exp >= 3'd3) begin
            norm_mant = {add_result[2:0], 2'b00};
            norm_exp  = larger_exp - 3'd2;
        end else if (add_result[1] && larger_exp >= 3'd4) begin
            norm_mant = {add_result[1:0], 3'b000};
            norm_exp  = larger_exp - 3'd3;
        end else if (add_result[0] && larger_exp >= 3'd5) begin
            norm_mant = {add_result[0], 4'b0000};
            norm_exp  = larger_exp - 3'd4;
        end
        // else: underflow, flush to zero (defaults already zero)

        model_result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                       ? {result_sign, 7'b0}
                       : {result_sign, norm_exp, norm_mant[3:0]};
    endtask

    task automatic check_against_model(
        input logic [7:0] a,
        input logic [7:0] b
    );
        logic [7:0] expected_result;
        logic       expected_overflow;

        model_fp_add(a, b, expected_result, expected_overflow);
        check_add(a, b, expected_result, expected_overflow,
                  $sformatf("golden a=%b b=%b", a, b), 1'b0);
    endtask


    task automatic check_add(
        input logic [7:0] a,
        input logic [7:0] b,
        input logic [7:0] expected_result,
        input logic       expected_overflow,
        input string      test_name,
        input bit         verbose = 1'b1
    );
        fp_a = a;
        fp_b = b;
        #1;

        if (fp_result === expected_result && overflow === expected_overflow) begin
            passed++;
            if (verbose)
                $display("PASS: %s", test_name);
        end else begin
            failed++;
            $error("FAIL: %s expected result=%b overflow=%b, got result=%b overflow=%b",
                   test_name, expected_result, expected_overflow, fp_result, overflow);
        end
    endtask

    initial begin
        $dumpfile("Simple_FPU/Output/fp_adder_sv.vcd");
        $dumpvars(0, tb_fp_adder_sv);

        passed = 0;
        failed = 0;
        fp_a = 0;
        fp_b = 0;

        // Same-sign addition
        check_add(8'b0_011_0000, 8'b0_011_0000, 8'b0_100_0000, 1'b0, "1.0 + 1.0 = 2.0");
        check_add(8'b0_011_1000, 8'b0_011_1000, 8'b0_100_1000, 1'b0, "1.5 + 1.5 = 3.0");
        check_add(8'b0_100_0000, 8'b0_011_0000, 8'b0_100_1000, 1'b0, "2.0 + 1.0 = 3.0");
        check_add(8'b0_101_0100, 8'b0_011_1000, 8'b0_101_1010, 1'b0, "5.0 + 1.5 = 6.5");
        check_add(8'b1_011_1000, 8'b1_011_1000, 8'b1_100_1000, 1'b0, "-1.5 + -1.5 = -3.0");

        // Different-sign addition
        check_add(8'b0_011_0000, 8'b1_011_0000, 8'b0_000_0000, 1'b0, "1.0 + -1.0 = 0.0");
        check_add(8'b0_100_1000, 8'b1_011_0000, 8'b0_100_0000, 1'b0, "3.0 + -1.0 = 2.0");
        check_add(8'b1_100_0000, 8'b0_011_0000, 8'b1_011_0000, 1'b0, "-2.0 + 1.0 = -1.0");
        check_add(8'b0_101_0000, 8'b1_011_0000, 8'b0_100_1000, 1'b0, "4.0 + -1.0 = 3.0");

        // Zero, boundary, and overflow cases
        check_add(8'b0_000_0000, 8'b0_100_1000, 8'b0_100_1000, 1'b0, "0.0 + 3.0 = 3.0");
        check_add(8'b0_100_0000, 8'b0_000_0000, 8'b0_100_0000, 1'b0, "2.0 + 0.0 = 2.0");
        check_add(8'b0_000_0000, 8'b0_000_0000, 8'b0_000_0000, 1'b0, "0.0 + 0.0 = 0.0");
        check_add(8'b0_001_0000, 8'b0_001_0000, 8'b0_010_0000, 1'b0, "0.25 + 0.25 = 0.5");
        check_add(8'b0_110_0000, 8'b0_101_0000, 8'b0_110_1000, 1'b0, "8.0 + 4.0 = 12.0");
        check_add(8'b0_111_1111, 8'b0_111_1111, 8'b0_111_1111, 1'b1, "31.0 + 31.0 saturates");

        // Exhaustive check against the independent golden model: every
        // possible 8-bit x 8-bit input pair (65536 combinations total).
        for (int a = 0; a < 256; a++) begin
            for (int b = 0; b < 256; b++) begin
                check_against_model(a[7:0], b[7:0]);
            end
        end

        $display("----------------------------------------");
        $display("Tests passed: %0d", passed);
        $display("Tests failed: %0d", failed);

        if (failed != 0)
            $fatal(1, "fp_adder verification failed");

        $finish;
    end

endmodule
