`timescale 1ns/1ps

module tb_fpu_pipe;

    reg        clk, rst;
    reg  [7:0] fp_a, fp_b;
    reg  [1:0] op;
    wire [7:0] fp_result;
    wire       gt, lt, eq, overflow, result_valid;
    wire       add_valid, mul_valid, cmp_valid;

    fpu_pipe uut (
        .clk(clk), .rst(rst),
        .fp_a(fp_a), .fp_b(fp_b), .op(op),
        .fp_result(fp_result),
        .gt(gt), .lt(lt), .eq(eq),
        .overflow(overflow), .result_valid(result_valid),
        .add_valid(add_valid), .mul_valid(mul_valid), .cmp_valid(cmp_valid)
    );

    always #5 clk = ~clk;

    integer cycle;

    initial begin
        $dumpfile("Optimized_FPU/Output/fpu_pipe.vcd");
        $dumpvars(0, tb_fpu_pipe);

        clk = 0; rst = 1; op = 2'b11;
        fp_a = 0; fp_b = 0; cycle = 0;

        $display("=== Pipelined FPU Tests ===");
        $display("OP: 00=Add(3cyc), 01=Sub(3cyc), 10=Mul(2cyc), 11=Cmp(1cyc)");
        $display("");

        @(posedge clk); cycle = cycle + 1;
        @(posedge clk); cycle = cycle + 1;
        @(negedge clk); rst = 0;

        // --- Addition tests (3-cycle latency) ---
        $display("--- ADDITION ---");

        @(negedge clk); cycle = cycle + 1;
        op = 2'b00;
        fp_a = 8'b0_011_0000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [ADD] 1.0 + 1.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [ADD] 2.0 + 1.0", cycle);

        // Wait for add results
        @(negedge clk); cycle = cycle + 1;
        fp_a = 0; fp_b = 0;

        repeat(3) begin
            @(negedge clk); cycle = cycle + 1;
        end

        // --- Subtraction tests (3-cycle latency) ---
        $display("");
        $display("--- SUBTRACTION ---");

        @(negedge clk); cycle = cycle + 1;
        op = 2'b01;
        fp_a = 8'b0_100_1000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [SUB] 3.0 - 1.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_011_0000; fp_b = 8'b0_100_1000;
        $display("Cycle %0d: [SUB] 1.0 - 3.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 0; fp_b = 0;

        repeat(3) begin
            @(negedge clk); cycle = cycle + 1;
        end

        // --- Multiplication tests (2-cycle latency) ---
        $display("");
        $display("--- MULTIPLICATION ---");

        @(negedge clk); cycle = cycle + 1;
        op = 2'b10;
        fp_a = 8'b0_100_0000; fp_b = 8'b0_100_1000;
        $display("Cycle %0d: [MUL] 2.0 * 3.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b1_011_1000; fp_b = 8'b0_100_0000;
        $display("Cycle %0d: [MUL] (-1.5) * 2.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 0; fp_b = 0;

        repeat(3) begin
            @(negedge clk); cycle = cycle + 1;
        end

        // --- Compare tests (1-cycle latency) ---
        $display("");
        $display("--- COMPARE ---");

        @(negedge clk); cycle = cycle + 1;
        op = 2'b11;
        fp_a = 8'b0_100_0000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [CMP] 2.0 vs 1.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_011_0000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [CMP] 1.0 vs 1.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 0; fp_b = 0; op = 0;

        repeat(2) begin
            @(negedge clk); cycle = cycle + 1;
        end

        $display("");
        $display("=== All tests complete ===");
        $finish;
    end

    // Monitor outputs — check per-unit valid to avoid display conflicts
    always @(posedge clk) begin
        #1;
        if (add_valid)
            $display("Cycle %0d: [OUTPUT] Result=%b OVF=%b", cycle, fp_result, overflow);
        else if (mul_valid)
            $display("Cycle %0d: [OUTPUT] Result=%b OVF=%b", cycle, fp_result, overflow);
        else if (cmp_valid)
            $display("Cycle %0d: [OUTPUT] GT=%b LT=%b EQ=%b", cycle, gt, lt, eq);
    end

endmodule
