`timescale 1ns/1ps

module tb_fp_adder;

    reg  [7:0] fp_a, fp_b;
    wire [7:0] fp_result;
    wire       overflow;

    fp_adder uut (
        .fp_a(fp_a), .fp_b(fp_b),
        .fp_result(fp_result), .overflow(overflow)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/fp_adder.vcd");
        $dumpvars(0, tb_fp_adder);
    end

    initial begin

        $display("=== Floating-Point Adder Tests (8-bit: S EEE MMMM, bias=3) ===");
        $display("");

        // --- Same-sign addition ---

        $display("Test 1: 1.0 + 1.0 = 2.0");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01000000");
        $display("");

        $display("Test 2: 1.5 + 1.5 = 3.0");
        fp_a = 8'b0_011_1000; fp_b = 8'b0_011_1000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01001000");
        $display("");

        $display("Test 3: 2.0 + 1.0 = 3.0 (different exponents)");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01001000");
        $display("");

        $display("Test 4: 5.0 + 1.5 = 6.5 (exp diff=2)");
        fp_a = 8'b0_101_0100; fp_b = 8'b0_011_1000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01011010");
        $display("");

        $display("Test 5: (-1.5) + (-1.5) = -3.0");
        fp_a = 8'b1_011_1000; fp_b = 8'b1_011_1000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 11001000");
        $display("");

        // --- Different-sign subtraction ---

        $display("Test 6: 1.0 + (-1.0) = 0.0 (cancellation)");
        fp_a = 8'b0_011_0000; fp_b = 8'b1_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 00000000");
        $display("");

        $display("Test 7: 3.0 + (-1.0) = 2.0");
        fp_a = 8'b0_100_1000; fp_b = 8'b1_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01000000");
        $display("");

        $display("Test 8: (-2.0) + 1.0 = -1.0");
        fp_a = 8'b1_100_0000; fp_b = 8'b0_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 10110000");
        $display("");

        $display("Test 9: 4.0 + (-1.0) = 3.0 (exp diff=2, subtract)");
        fp_a = 8'b0_101_0000; fp_b = 8'b1_011_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01001000");
        $display("");

        // --- Zero input handling ---

        $display("Test 10: 0.0 + 3.0 = 3.0");
        fp_a = 8'b0_000_0000; fp_b = 8'b0_100_1000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01001000");
        $display("");

        $display("Test 11: 2.0 + 0.0 = 2.0");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_000_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01000000");
        $display("");

        $display("Test 12: 0.0 + 0.0 = 0.0");
        fp_a = 8'b0_000_0000; fp_b = 8'b0_000_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 00000000");
        $display("");

        // --- Overflow ---

        $display("Test 13: 31.0 + 31.0 = overflow (saturate)");
        fp_a = 8'b0_111_1111; fp_b = 8'b0_111_1111; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01111111, OVF=1");
        $display("");

        // --- Edge cases ---

        $display("Test 14: 0.25 + 0.25 = 0.5");
        fp_a = 8'b0_001_0000; fp_b = 8'b0_001_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 00100000");
        $display("");

        $display("Test 15: 8.0 + 4.0 = 12.0");
        fp_a = 8'b0_110_0000; fp_b = 8'b0_101_0000; #10;
        $display("  A=%b  B=%b  Result=%b  OVF=%b", fp_a, fp_b, fp_result, overflow);
        $display("  Expected: 01101000");
        $display("");

        $display("=== All tests complete ===");
        $finish;

    end

endmodule
