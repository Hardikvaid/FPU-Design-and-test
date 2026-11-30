`timescale 1ns/1ps

module tb_fp_extract;

    reg  [7:0] fp;
    wire        sign;
    wire [2:0]  exponent;
    wire [4:0]  mantissa;
    wire        is_zero;

    fp_extract uut (
        .fp(fp),
        .sign(sign),
        .exponent(exponent),
        .mantissa(mantissa),
        .is_zero(is_zero)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/fp_extract.vcd");
        $dumpvars(0, tb_fp_extract);
    end

    initial begin

        $display("Time\tInput\t\tSign\tExp\tMantissa\tZero");
        $display("----\t-----\t\t----\t---\t--------\t----");
        $monitor("%0t\t%b\t%b\t%b\t%b\t\t%b",
                 $time, fp, sign, exponent, mantissa, is_zero);

        // +1.0 = 0_011_0000 → sign=0, exp=3, mantissa=1.0000
        fp = 8'b0_011_0000; #10;

        // +2.0 = 0_100_0000 → sign=0, exp=4, mantissa=1.0000
        fp = 8'b0_100_0000; #10;

        // +1.5 = 0_011_1000 → sign=0, exp=3, mantissa=1.1000
        fp = 8'b0_011_1000; #10;

        // +3.0 = 0_100_1000 → sign=0, exp=4, mantissa=1.1000
        fp = 8'b0_100_1000; #10;

        // -1.0 = 1_011_0000 → sign=1, exp=3, mantissa=1.0000
        fp = 8'b1_011_0000; #10;

        // +5.0 = 0_101_0100 → sign=0, exp=5, mantissa=1.0100
        fp = 8'b0_101_0100; #10;

        // +0.0 = 0_000_0000 → sign=0, exp=0, mantissa=0.0000, zero=1
        fp = 8'b0_000_0000; #10;

        // -0.0 = 1_000_0000 → sign=1, exp=0, mantissa=0.0000, zero=1
        fp = 8'b1_000_0000; #10;

        // max positive = 0_111_1111 → sign=0, exp=7, mantissa=1.1111
        fp = 8'b0_111_1111; #10;

        // smallest normalized = 0_001_0000 → sign=0, exp=1, mantissa=1.0000
        fp = 8'b0_001_0000; #10;

        $finish;

    end

endmodule
