`timescale 1ns/1ps

module tb_fp_adder_pipe;

    reg        clk, rst, enable;
    reg  [7:0] fp_a, fp_b;
    wire [7:0] fp_result;
    wire       overflow, result_valid;

    fp_adder_pipe uut (
        .clk(clk), .rst(rst), .enable(enable),
        .fp_a(fp_a), .fp_b(fp_b),
        .fp_result(fp_result), .overflow(overflow),
        .result_valid(result_valid)
    );

    always #5 clk = ~clk;

    integer cycle;

    initial begin
        $dumpfile("Optimized_FPU/Output/fp_adder_pipe.vcd");
        $dumpvars(0, tb_fp_adder_pipe);

        clk = 0; rst = 1; enable = 0;
        fp_a = 0; fp_b = 0; cycle = 0;

        $display("=== Pipelined FP Adder (3-stage, 3-cycle latency) ===");
        $display("Pipeline: S1=Extract+Compare | S2=Shift+Add | S3=Normalize+Assemble");
        $display("");

        // Reset for 2 cycles
        @(posedge clk); cycle = cycle + 1;
        @(posedge clk); cycle = cycle + 1;
        @(negedge clk); rst = 0;

        // --- Feed 5 operations back-to-back (1 per cycle) ---

        @(negedge clk); cycle = cycle + 1;
        enable = 1;
        fp_a = 8'b0_011_0000; fp_b = 8'b0_011_0000;
        $display("Cycle %0d: [INPUT]  1.0 + 1.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_100_0000; fp_b = 8'b0_100_1000;
        $display("Cycle %0d: [INPUT]  2.0 + 3.0", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_101_0100; fp_b = 8'b0_011_1000;
        $display("Cycle %0d: [INPUT]  5.0 + 1.5", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b0_011_0000; fp_b = 8'b1_011_0000;
        $display("Cycle %0d: [INPUT]  1.0 + (-1.0)", cycle);

        @(negedge clk); cycle = cycle + 1;
        fp_a = 8'b1_011_1000; fp_b = 8'b1_011_1000;
        $display("Cycle %0d: [INPUT]  (-1.5) + (-1.5)", cycle);

        @(negedge clk); cycle = cycle + 1;
        enable = 0;
        fp_a = 0; fp_b = 0;
        $display("Cycle %0d: [INPUT]  -- pipeline draining --", cycle);

        // Let pipeline drain
        repeat(4) begin
            @(negedge clk); cycle = cycle + 1;
        end

        $display("");
        $display("=== Test complete ===");
        $finish;
    end

    // Monitor outputs on every rising edge
    always @(posedge clk) begin
        #1; // sample after clock edge settles
        if (result_valid)
            $display("Cycle %0d: [OUTPUT] Result=%b OVF=%b", cycle, fp_result, overflow);
    end

endmodule
