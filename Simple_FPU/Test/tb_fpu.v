`timescale 1ns/1ps

module tb_fpu;

    reg  [7:0] fp_a, fp_b;
    reg  [1:0] op;
    wire [7:0] fp_result;
    wire       gt, lt, eq, overflow;

    fpu uut (
        .fp_a(fp_a), .fp_b(fp_b), .op(op),
        .fp_result(fp_result),
        .gt(gt), .lt(lt), .eq(eq), .overflow(overflow)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/fpu.vcd");
        $dumpvars(0, tb_fpu);
    end

    initial begin

        $display("=== FPU Top Module Tests ===");
        $display("OP: 00=Add, 01=Sub, 10=Mul, 11=Cmp");
        $display("");

        // --- Addition (op=00) ---

        $display("--- ADDITION ---");
        $display("Test 1: 2.0 + 1.0 = 3.0");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000; op = 2'b00; #10;
        $display("  Result=%b  OVF=%b  Expected: 01001000", fp_result, overflow);
        $display("");

        $display("Test 2: 5.0 + 1.5 = 6.5");
        fp_a = 8'b0_101_0100; fp_b = 8'b0_011_1000; op = 2'b00; #10;
        $display("  Result=%b  OVF=%b  Expected: 01011010", fp_result, overflow);
        $display("");

        // --- Subtraction (op=01) ---

        $display("--- SUBTRACTION ---");
        $display("Test 3: 3.0 - 1.0 = 2.0");
        fp_a = 8'b0_100_1000; fp_b = 8'b0_011_0000; op = 2'b01; #10;
        $display("  Result=%b  OVF=%b  Expected: 01000000", fp_result, overflow);
        $display("");

        $display("Test 4: 1.0 - 3.0 = -2.0");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_100_1000; op = 2'b01; #10;
        $display("  Result=%b  OVF=%b  Expected: 11000000", fp_result, overflow);
        $display("");

        $display("Test 5: 5.0 - 5.0 = 0.0");
        fp_a = 8'b0_101_0100; fp_b = 8'b0_101_0100; op = 2'b01; #10;
        $display("  Result=%b  OVF=%b  Expected: 00000000", fp_result, overflow);
        $display("");

        $display("Test 6: (-1.0) - 1.0 = -2.0");
        fp_a = 8'b1_011_0000; fp_b = 8'b0_011_0000; op = 2'b01; #10;
        $display("  Result=%b  OVF=%b  Expected: 11000000", fp_result, overflow);
        $display("");

        $display("Test 7: (-1.0) - (-2.0) = 1.0");
        fp_a = 8'b1_011_0000; fp_b = 8'b1_100_0000; op = 2'b01; #10;
        $display("  Result=%b  OVF=%b  Expected: 00110000", fp_result, overflow);
        $display("");

        // --- Multiplication (op=10) ---

        $display("--- MULTIPLICATION ---");
        $display("Test 8: 2.0 * 3.0 = 6.0");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_100_1000; op = 2'b10; #10;
        $display("  Result=%b  OVF=%b  Expected: 01011000", fp_result, overflow);
        $display("");

        $display("Test 9: (-1.5) * 2.0 = -3.0");
        fp_a = 8'b1_011_1000; fp_b = 8'b0_100_0000; op = 2'b10; #10;
        $display("  Result=%b  OVF=%b  Expected: 11001000", fp_result, overflow);
        $display("");

        $display("Test 10: 4.0 * 0.0 = 0.0");
        fp_a = 8'b0_101_0000; fp_b = 8'b0_000_0000; op = 2'b10; #10;
        $display("  Result=%b  OVF=%b  Expected: 00000000", fp_result, overflow);
        $display("");

        // --- Compare (op=11) ---

        $display("--- COMPARE ---");
        $display("Test 11: 2.0 vs 1.0 -> GT");
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000; op = 2'b11; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: GT=1", gt, lt, eq);
        $display("");

        $display("Test 12: 1.0 vs 2.0 -> LT");
        fp_a = 8'b0_011_0000; fp_b = 8'b0_100_0000; op = 2'b11; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: LT=1", gt, lt, eq);
        $display("");

        $display("Test 13: 1.5 vs 1.5 -> EQ");
        fp_a = 8'b0_011_1000; fp_b = 8'b0_011_1000; op = 2'b11; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: EQ=1", gt, lt, eq);
        $display("");

        $display("Test 14: -2.0 vs 1.0 -> LT");
        fp_a = 8'b1_100_0000; fp_b = 8'b0_011_0000; op = 2'b11; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: LT=1", gt, lt, eq);
        $display("");

        $display("=== All tests complete ===");
        $finish;

    end

endmodule
