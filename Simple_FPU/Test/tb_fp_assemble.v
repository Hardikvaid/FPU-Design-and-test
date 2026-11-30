`timescale 1ns/1ps

module tb_fp_assemble;

    reg         sign;
    reg  [2:0]  exponent;
    reg  [4:0]  mantissa;
    wire [7:0]  fp;

    fp_assemble uut (
        .sign(sign),
        .exponent(exponent),
        .mantissa(mantissa),
        .fp(fp)
    );

    initial begin
        $dumpfile("Simple_FPU/Output/fp_assemble.vcd");
        $dumpvars(0, tb_fp_assemble);
    end

    initial begin

        $display("Time\tSign\tExp\tMantissa\tOutput");
        $display("----\t----\t---\t--------\t------");
        $monitor("%0t\t%b\t%b\t%b\t\t%b",
                 $time, sign, exponent, mantissa, fp);

        // +1.0 → 0_011_0000
        sign = 0; exponent = 3'b011; mantissa = 5'b1_0000; #10;

        // +2.0 → 0_100_0000
        sign = 0; exponent = 3'b100; mantissa = 5'b1_0000; #10;

        // +1.5 → 0_011_1000
        sign = 0; exponent = 3'b011; mantissa = 5'b1_1000; #10;

        // +3.0 → 0_100_1000
        sign = 0; exponent = 3'b100; mantissa = 5'b1_1000; #10;

        // -1.0 → 1_011_0000
        sign = 1; exponent = 3'b011; mantissa = 5'b1_0000; #10;

        // +5.0 → 0_101_0100
        sign = 0; exponent = 3'b101; mantissa = 5'b1_0100; #10;

        // zero → 0_000_0000
        sign = 0; exponent = 3'b000; mantissa = 5'b0_0000; #10;

        // -zero → 1_000_0000
        sign = 1; exponent = 3'b000; mantissa = 5'b0_0000; #10;

        // max → 0_111_1111
        sign = 0; exponent = 3'b111; mantissa = 5'b1_1111; #10;

        $finish;

    end

endmodule
