`timescale 1ns/1ps

module tb_alu_fpu;

    reg  [7:0] A, B;
    reg  [3:0] OP;
    wire [7:0] Result;
    wire       fp_gt, fp_lt, fp_eq, fp_overflow;

    alu_fpu uut (
        .A(A), .B(B), .OP(OP),
        .Result(Result),
        .fp_gt(fp_gt), .fp_lt(fp_lt), .fp_eq(fp_eq),
        .fp_overflow(fp_overflow)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/alu_fpu.vcd");
        $dumpvars(0, tb_alu_fpu);
    end

    initial begin

        $display("=== ALU+FPU Combined Tests ===");
        $display("OP[3]=0: Integer | OP[3]=1: Float");
        $display("");

        // --- Integer operations (OP[3]=0) ---

        $display("--- INTEGER PATH ---");

        $display("Test 1: Int Add: 10 + 5 = 15");
        A = 10; B = 5; OP = 4'b0_000; #10;
        $display("  Result=%d  Expected: 15", Result);

        $display("Test 2: Int Sub: 10 - 5 = 5");
        A = 10; B = 5; OP = 4'b0_001; #10;
        $display("  Result=%d  Expected: 5", Result);

        $display("Test 3: Int AND: 204 & 170 = 136");
        A = 204; B = 170; OP = 4'b0_010; #10;
        $display("  Result=%d  Expected: 136", Result);

        $display("Test 4: Int OR: 204 | 170 = 238");
        A = 204; B = 170; OP = 4'b0_011; #10;
        $display("  Result=%d  Expected: 238", Result);

        $display("Test 5: Int XOR: 204 ^ 170 = 102");
        A = 204; B = 170; OP = 4'b0_100; #10;
        $display("  Result=%d  Expected: 102", Result);

        $display("Test 6: Int NOT: ~204 = 51");
        A = 204; B = 0; OP = 4'b0_101; #10;
        $display("  Result=%d  Expected: 51", Result);

        $display("Test 7: Int SHL: 15 << 1 = 30");
        A = 15; B = 0; OP = 4'b0_110; #10;
        $display("  Result=%d  Expected: 30", Result);

        $display("Test 8: Int SHR: 240 >> 1 = 120");
        A = 240; B = 0; OP = 4'b0_111; #10;
        $display("  Result=%d  Expected: 120", Result);

        $display("");

        // --- Float operations (OP[3]=1) ---

        $display("--- FLOAT PATH ---");

        $display("Test 9: Float Add: 2.0 + 1.0 = 3.0");
        A = 8'b0_100_0000; B = 8'b0_011_0000; OP = 4'b1_000; #10;
        $display("  Result=%b  OVF=%b  Expected: 01001000", Result, fp_overflow);

        $display("Test 10: Float Sub: 3.0 - 1.0 = 2.0");
        A = 8'b0_100_1000; B = 8'b0_011_0000; OP = 4'b1_001; #10;
        $display("  Result=%b  OVF=%b  Expected: 01000000", Result, fp_overflow);

        $display("Test 11: Float Mul: 2.0 * 3.0 = 6.0");
        A = 8'b0_100_0000; B = 8'b0_100_1000; OP = 4'b1_010; #10;
        $display("  Result=%b  OVF=%b  Expected: 01011000", Result, fp_overflow);

        $display("Test 12: Float Cmp: 2.0 vs 1.0 -> GT");
        A = 8'b0_100_0000; B = 8'b0_011_0000; OP = 4'b1_011; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: GT=1", fp_gt, fp_lt, fp_eq);

        $display("Test 13: Float Sub: 1.0 - 3.0 = -2.0");
        A = 8'b0_011_0000; B = 8'b0_100_1000; OP = 4'b1_001; #10;
        $display("  Result=%b  OVF=%b  Expected: 11000000", Result, fp_overflow);

        $display("Test 14: Float Mul: (-1.5) * 2.0 = -3.0");
        A = 8'b1_011_1000; B = 8'b0_100_0000; OP = 4'b1_010; #10;
        $display("  Result=%b  OVF=%b  Expected: 11001000", Result, fp_overflow);

        $display("Test 15: Float Cmp: -2.0 vs -1.0 -> LT");
        A = 8'b1_100_0000; B = 8'b1_011_0000; OP = 4'b1_011; #10;
        $display("  GT=%b LT=%b EQ=%b  Expected: LT=1", fp_gt, fp_lt, fp_eq);

        $display("Test 16: Float Add: 8.0 + 4.0 = 12.0");
        A = 8'b0_110_0000; B = 8'b0_101_0000; OP = 4'b1_000; #10;
        $display("  Result=%b  OVF=%b  Expected: 01101000", Result, fp_overflow);

        $display("");
        $display("=== All tests complete ===");
        $finish;

    end

endmodule
