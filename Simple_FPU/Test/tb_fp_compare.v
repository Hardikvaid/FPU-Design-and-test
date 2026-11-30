`timescale 1ns/1ps

module tb_fp_compare;

    reg  [7:0] fp_a, fp_b;
    wire       gt, lt, eq;

    fp_compare uut (
        .fp_a(fp_a), .fp_b(fp_b),
        .gt(gt), .lt(lt), .eq(eq)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/fp_compare.vcd");
        $dumpvars(0, tb_fp_compare);
    end

    initial begin

        $display("=== Floating-Point Compare Tests (8-bit: S EEE MMMM, bias=3) ===");
        $display("");

        $display("Test 1: 1.0 vs 1.0 -> EQ");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 2: 2.0 vs 1.0 -> GT");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 3: 1.0 vs 2.0 -> LT");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_100_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 4: -1.0 vs 1.0 -> LT");
        fp_a = 8'b1_011_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 5: 1.0 vs -1.0 -> GT");
        fp_a = 8'b0_011_0000; fp_b = 8'b1_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 6: -2.0 vs -1.0 -> LT (more negative)");
        fp_a = 8'b1_100_0000; fp_b = 8'b1_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 7: -1.0 vs -2.0 -> GT");
        fp_a = 8'b1_011_0000; fp_b = 8'b1_100_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 8: 0.0 vs 0.0 -> EQ");
        fp_a = 8'b0_000_0000; fp_b = 8'b0_000_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 9: 0.0 vs 1.0 -> LT");
        fp_a = 8'b0_000_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 10: 1.0 vs 0.0 -> GT");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_000_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 11: -1.0 vs 0.0 -> LT");
        fp_a = 8'b1_011_0000; fp_b = 8'b0_000_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 12: 1.5 vs 1.0 -> GT (same exp, different mant)");
        fp_a = 8'b0_011_1000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 13: 31.0 vs 0.25 -> GT (extreme range)");
        fp_a = 8'b0_111_1111; fp_b = 8'b0_001_0000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("Test 14: -1.5 vs -1.5 -> EQ (negative equal)");
        fp_a = 8'b1_011_1000; fp_b = 8'b1_011_1000; #10;
        $display("  A=%b  B=%b  GT=%b LT=%b EQ=%b", fp_a, fp_b, gt, lt, eq);
        $display("");

        $display("=== All tests complete ===");
        $finish;

    end

endmodule
