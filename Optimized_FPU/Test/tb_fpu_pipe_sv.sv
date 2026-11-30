// SystemVerilog self-checking testbench for the pipelined FPU.
// Uses only SV features supported by Icarus Verilog (-g2012):
// logic, enum, packed struct, queues, automatic tasks, immediate assertions.
// The class/interface/covergroup/UVM style is shown in tb_fpu_pipe_uvm_style.sv.
`timescale 1ns/1ps

module tb_fpu_pipe_sv;

    // ==================================================================
    // 1. SystemVerilog types
    // ==================================================================
    typedef enum logic [1:0] {
        OP_ADD = 2'b00,
        OP_SUB = 2'b01,
        OP_MUL = 2'b10,
        OP_CMP = 2'b11
    } op_e;

    // One issued operation plus everything the scoreboard must compare later.
    typedef struct packed {
        logic [1:0] op;
        logic [7:0] a;
        logic [7:0] b;
        logic [7:0] exp_result;
        logic       exp_overflow;
        logic       exp_gt;
        logic       exp_lt;
        logic       exp_eq;
    } txn_t;

    localparam int TXN_W = 30;   // total width of txn_t

    // ==================================================================
    // 2. DUT connections - `logic` replaces reg/wire everywhere
    // ==================================================================
    logic       clk;
    logic       rst;
    logic [7:0] fp_a, fp_b;
    logic [1:0] op;

    logic [7:0] fp_result;
    logic       gt, lt, eq;
    logic       overflow, result_valid;
    logic       add_valid, mul_valid, cmp_valid;

    fpu_pipe dut (
        .clk(clk), .rst(rst),
        .fp_a(fp_a), .fp_b(fp_b), .op(op),
        .fp_result(fp_result),
        .gt(gt), .lt(lt), .eq(eq),
        .overflow(overflow), .result_valid(result_valid),
        .add_valid(add_valid), .mul_valid(mul_valid), .cmp_valid(cmp_valid)
    );

    always #5 clk = ~clk;

    // ==================================================================
    // 3. Scoreboard storage - one queue per pipeline, because the three
    //    units have different latencies (add 3, mul 2, compare 1).
    // ==================================================================
    // Icarus cannot hold structs in a queue, so each entry is stored as the
    // equivalent packed bit vector and converted back into txn_t on pop.
    logic [TXN_W-1:0] add_q[$];
    logic [TXN_W-1:0] mul_q[$];
    logic [TXN_W-1:0] cmp_q[$];

    int passed, failed, checks_add, checks_mul, checks_cmp;
    bit  checking;   // scoreboard is idle until reset is released

    // Lightweight coverage counters (a real covergroup is in the UVM-style TB)
    int cov_op[4];
    int cov_overflow_seen;
    int cov_zero_result;
    int cov_gt, cov_lt, cov_eq;

    // ==================================================================
    // 4. Reference model - mirrors the pipelined RTL exactly
    // ==================================================================
    function automatic logic [2:0] lzc6(input logic [5:0] d);
        casez (d)
            6'b1?????: lzc6 = 3'd0;
            6'b01????: lzc6 = 3'd1;
            6'b001???: lzc6 = 3'd2;
            6'b0001??: lzc6 = 3'd3;
            6'b00001?: lzc6 = 3'd4;
            6'b000001: lzc6 = 3'd5;
            default:   lzc6 = 3'd0;
        endcase
    endfunction

    // fp_adder_pipe model (stage 1 extract/compare, stage 2 shift/add,
    // stage 3 leading-zero-count normalize + assemble)
    task automatic model_add(
        input  logic [7:0] a,
        input  logic [7:0] b,
        output logic [7:0] result,
        output logic       ovf
    );
        logic       sign_a, sign_b;
        logic [2:0] exp_a, exp_b, exp_diff, larger_exp;
        logic [4:0] mant_a, mant_b, smaller, shifted, mant_lg;
        logic       a_larger, sign_lg, sign_sm, same, lg_ge, res_sign;
        logic [5:0] sum, res, shifted_up;
        logic [2:0] lz, left_shift, norm_exp;
        logic [4:0] norm_mant;
        logic       all_zero, is_carry;

        sign_a = a[7];
        sign_b = b[7];
        exp_a  = a[6:4];
        exp_b  = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};

        a_larger   = (exp_a >= exp_b);
        exp_diff   = a_larger ? (exp_a - exp_b) : (exp_b - exp_a);
        larger_exp = a_larger ? exp_a : exp_b;

        smaller = a_larger ? mant_b : mant_a;
        shifted = smaller >> exp_diff;
        mant_lg = a_larger ? mant_a : mant_b;
        sign_lg = a_larger ? sign_a : sign_b;
        sign_sm = a_larger ? sign_b : sign_a;

        same  = (sign_lg == sign_sm);
        lg_ge = (mant_lg >= shifted);
        sum   = {1'b0, mant_lg} + {1'b0, shifted};

        res      = same ? sum
                        : (lg_ge ? ({1'b0, mant_lg} - {1'b0, shifted})
                                 : ({1'b0, shifted} - {1'b0, mant_lg}));
        res_sign = same ? sign_lg : (lg_ge ? sign_lg : sign_sm);

        lz         = lzc6(res);
        all_zero   = (res == 6'b0);
        is_carry   = (lz == 3'd0);
        left_shift = is_carry ? 3'd0 : (lz - 3'd1);
        shifted_up = res << left_shift;

        ovf       = 1'b0;
        norm_mant = 5'b0;
        norm_exp  = 3'b0;

        if (all_zero) begin
            // zero result
        end
        else if (is_carry) begin
            if (larger_exp == 3'b111) begin
                ovf       = 1'b1;
                norm_mant = 5'b11111;
                norm_exp  = 3'b111;
            end else begin
                norm_mant = res[5:1];
                norm_exp  = larger_exp + 3'd1;
            end
        end
        else if ({1'b0, larger_exp} > {1'b0, left_shift}) begin
            norm_mant = shifted_up[4:0];
            norm_exp  = larger_exp - left_shift;
        end
        // else: underflow, flush to zero

        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                 ? {res_sign, 7'b0}
                 : {res_sign, norm_exp, norm_mant[3:0]};
    endtask

    // fp_multiplier_pipe model
    task automatic model_mul(
        input  logic [7:0] a,
        input  logic [7:0] b,
        output logic [7:0] result,
        output logic       ovf
    );
        logic       sign_a, sign_b, zero_a, zero_b, either_zero;
        logic [2:0] exp_a, exp_b, norm_exp;
        logic [4:0] mant_a, mant_b, norm_mant;
        logic [9:0] product;
        logic       prod_shift, res_sign, final_sign;
        logic [3:0] exp_sum, exp_adj, exp_result;

        sign_a = a[7];
        sign_b = b[7];
        exp_a  = a[6:4];
        exp_b  = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0);
        zero_b = (b[6:0] == 7'b0);

        res_sign    = sign_a ^ sign_b;
        product     = mant_a * mant_b;
        prod_shift  = product[9];
        exp_sum     = {1'b0, exp_a} + {1'b0, exp_b};
        exp_adj     = exp_sum + {3'b0, prod_shift};
        either_zero = zero_a | zero_b;
        exp_result  = exp_adj - 4'd3;

        ovf       = 1'b0;
        norm_mant = 5'b0;
        norm_exp  = 3'b0;

        if (either_zero) begin
            // zero
        end
        else if (exp_adj > 4'd10) begin
            ovf       = 1'b1;
            norm_mant = 5'b11111;
            norm_exp  = 3'b111;
        end
        else if (exp_adj < 4'd4) begin
            // underflow, flush to zero
        end
        else begin
            norm_exp  = exp_result[2:0];
            norm_mant = prod_shift ? product[9:5] : product[8:4];
        end

        final_sign = either_zero ? 1'b0 : res_sign;
        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                 ? {final_sign, 7'b0}
                 : {final_sign, norm_exp, norm_mant[3:0]};
    endtask

    // fp_compare_pipe model
    task automatic model_cmp(
        input  logic [7:0] a,
        input  logic [7:0] b,
        output logic       o_gt,
        output logic       o_lt,
        output logic       o_eq
    );
        logic       sign_a, sign_b, zero_a, zero_b;
        logic [2:0] exp_a, exp_b;
        logic [4:0] mant_a, mant_b;

        sign_a = a[7];
        sign_b = b[7];
        exp_a  = a[6:4];
        exp_b  = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0);
        zero_b = (b[6:0] == 7'b0);

        o_gt = 0; o_lt = 0; o_eq = 0;

        if (zero_a && zero_b)          o_eq = 1;
        else if (zero_a)               begin if (sign_b) o_gt = 1; else o_lt = 1; end
        else if (zero_b)               begin if (sign_a) o_lt = 1; else o_gt = 1; end
        else if (sign_a != sign_b)     begin if (sign_a) o_lt = 1; else o_gt = 1; end
        else if (exp_a > exp_b)        begin if (sign_a) o_lt = 1; else o_gt = 1; end
        else if (exp_a < exp_b)        begin if (sign_a) o_gt = 1; else o_lt = 1; end
        else if (mant_a > mant_b)      begin if (sign_a) o_lt = 1; else o_gt = 1; end
        else if (mant_a < mant_b)      begin if (sign_a) o_gt = 1; else o_lt = 1; end
        else                           o_eq = 1;
    endtask

    // ==================================================================
    // 5. Driver - one transaction per clock, pushed to the scoreboard
    // ==================================================================
    // Computes the expected response for one issued operation and stores it in
    // the queue belonging to that unit.
    task automatic push_expected(input logic [1:0] o, input logic [7:0] a, input logic [7:0] b);
        txn_t t;
        logic [7:0] r;
        logic       v, g, l, e;
        logic [7:0] b_eff;

        t.op = o;
        t.a  = a;
        t.b  = b;
        r = 8'b0; v = 1'b0; g = 1'b0; l = 1'b0; e = 1'b0;

        case (o)
            OP_ADD: model_add(a, b, r, v);
            OP_SUB: begin
                        b_eff = {~b[7], b[6:0]};   // DUT flips B's sign and reuses the adder
                        model_add(a, b_eff, r, v);
                    end
            OP_MUL: model_mul(a, b, r, v);
            OP_CMP: model_cmp(a, b, g, l, e);
        endcase

        t.exp_result   = r;
        t.exp_overflow = v;
        t.exp_gt       = g;
        t.exp_lt       = l;
        t.exp_eq       = e;

        cov_op[o]++;
        if (v) cov_overflow_seen++;
        if (o != OP_CMP && r[6:0] == 7'b0) cov_zero_result++;
        if (g) cov_gt++;
        if (l) cov_lt++;
        if (e) cov_eq++;

        case (o)
            OP_ADD, OP_SUB: add_q.push_back(TXN_W'(t));
            OP_MUL:         mul_q.push_back(TXN_W'(t));
            OP_CMP:         cmp_q.push_back(TXN_W'(t));
        endcase
    endtask

    task automatic drive(input logic [1:0] o, input logic [7:0] a, input logic [7:0] b);
        @(negedge clk);
        op   = o;
        fp_a = a;
        fp_b = b;
        push_expected(o, a, b);
    endtask

    // Idle cycles still drive a legal opcode; compare is the cheapest filler
    // and keeps the adder/multiplier pipelines from overlapping.
    task automatic idle(input int n);
        repeat (n) drive(OP_CMP, 8'h00, 8'h00);
    endtask

    // ==================================================================
    // 6. Monitor + scoreboard, sampled just after each rising edge
    // ==================================================================
    function automatic string op_name(input logic [1:0] o);
        case (o)
            OP_ADD: op_name = "ADD";
            OP_SUB: op_name = "SUB";
            OP_MUL: op_name = "MUL";
            default: op_name = "CMP";
        endcase
    endfunction

    task automatic score(input txn_t t, input bit ok, input string got);
        if (ok) begin
            passed++;
        end else begin
            failed++;
            $error("FAIL %s a=%b b=%b : expected %s, got %s",
                   op_name(t.op), t.a, t.b,
                   (t.op == OP_CMP)
                     ? $sformatf("gt=%b lt=%b eq=%b", t.exp_gt, t.exp_lt, t.exp_eq)
                     : $sformatf("result=%b ovf=%b", t.exp_result, t.exp_overflow),
                   got);
        end
    endtask

    always @(posedge clk) begin
        txn_t t;
        #1;   // sample after the registers settle

        if (checking) begin
            // Structural assertions about the wrapper itself
            assert (result_valid === (add_valid | mul_valid | cmp_valid))
              else $error("result_valid does not match the per-unit valid flags");
            assert (!(add_valid && mul_valid))
              else $error("adder and multiplier results collide on fp_result");

            if (add_valid) begin
                if (add_q.size() == 0) begin
                    failed++; $error("unexpected add_valid with empty scoreboard");
                end else begin
                    t = txn_t'(add_q.pop_front());
                    checks_add++;
                    score(t, (fp_result === t.exp_result) && (overflow === t.exp_overflow),
                          $sformatf("result=%b ovf=%b", fp_result, overflow));
                end
            end

            if (mul_valid) begin
                if (mul_q.size() == 0) begin
                    failed++; $error("unexpected mul_valid with empty scoreboard");
                end else begin
                    t = txn_t'(mul_q.pop_front());
                    checks_mul++;
                    score(t, (fp_result === t.exp_result) && (overflow === t.exp_overflow),
                          $sformatf("result=%b ovf=%b", fp_result, overflow));
                end
            end

            if (cmp_valid) begin
                assert ((gt + lt + eq) == 1)
                  else $error("compare outputs are not one-hot: gt=%b lt=%b eq=%b", gt, lt, eq);
                if (cmp_q.size() == 0) begin
                    failed++; $error("unexpected cmp_valid with empty scoreboard");
                end else begin
                    t = txn_t'(cmp_q.pop_front());
                    checks_cmp++;
                    score(t, (gt === t.exp_gt) && (lt === t.exp_lt) && (eq === t.exp_eq),
                          $sformatf("gt=%b lt=%b eq=%b", gt, lt, eq));
                end
            end
        end
    end

    // ==================================================================
    // 7. Test sequences
    // ==================================================================
    task automatic directed_tests();
        $display("--- Directed tests ---");
        // op, a, b   (format: S EEE MMMM, bias 3)
        drive(OP_ADD, 8'b0_011_0000, 8'b0_011_0000); idle(4); // 1.0 + 1.0
        drive(OP_ADD, 8'b0_100_0000, 8'b0_100_1000); idle(4); // 2.0 + 3.0
        drive(OP_ADD, 8'b0_101_0100, 8'b0_011_1000); idle(4); // 5.0 + 1.5
        drive(OP_ADD, 8'b0_011_0000, 8'b1_011_0000); idle(4); // 1.0 + (-1.0)
        drive(OP_ADD, 8'b0_111_1111, 8'b0_111_1111); idle(4); // overflow
        drive(OP_SUB, 8'b0_100_1000, 8'b0_011_0000); idle(4); // 3.0 - 1.0
        drive(OP_SUB, 8'b0_011_0000, 8'b0_011_0000); idle(4); // 1.0 - 1.0
        drive(OP_MUL, 8'b0_011_0000, 8'b0_100_0000); idle(3); // 1.0 * 2.0
        drive(OP_MUL, 8'b0_100_1000, 8'b1_011_1000); idle(3); // 3.0 * (-1.5)
        drive(OP_MUL, 8'b0_000_0000, 8'b0_101_0000); idle(3); // 0.0 * 4.0
        drive(OP_MUL, 8'b0_111_1111, 8'b0_111_1111); idle(3); // overflow
        drive(OP_CMP, 8'b0_100_0000, 8'b0_011_0000); idle(2); // 2.0 > 1.0
        drive(OP_CMP, 8'b1_100_0000, 8'b0_011_0000); idle(2); // -2.0 < 1.0
        drive(OP_CMP, 8'b0_011_0000, 8'b0_011_0000); idle(2); // 1.0 == 1.0
    endtask

    // Back-to-back issue: one operation per clock, exercising full throughput.
    task automatic burst(input logic [1:0] o, input int count);
        logic [7:0] a, b;
        for (int i = 0; i < count; i++) begin
            a = $urandom_range(0, 255);
            b = $urandom_range(0, 255);
            drive(o, a, b);
        end
        idle(4);   // drain
    endtask

    task automatic exhaustive(input logic [1:0] o);
        for (int a = 0; a < 256; a++)
            for (int b = 0; b < 256; b++)
                drive(o, a[7:0], b[7:0]);
        idle(4);
    endtask

    task automatic random_mixed(input int count);
        logic [1:0]  o;
        logic [7:0]  a, b;
        for (int i = 0; i < count; i++) begin
            o = $urandom_range(0, 3);
            a = $urandom_range(0, 255);
            b = $urandom_range(0, 255);
            drive(o, a, b);
            idle(4);   // keep the three pipelines from overlapping
        end
    endtask

    // ==================================================================
    // 8. Main
    // ==================================================================
    initial begin
        $dumpfile("Optimized_FPU/Output/fpu_pipe_sv.vcd");
        $dumpvars(0, tb_fpu_pipe_sv);

        clk = 0; rst = 1; op = OP_CMP;
        fp_a = 0; fp_b = 0;
        passed = 0; failed = 0;
        checks_add = 0; checks_mul = 0; checks_cmp = 0;
        checking = 0;

        $display("=== SystemVerilog verification of fpu_pipe ===");
        $display("Latency: add/sub = 3 cycles, mul = 2 cycles, compare = 1 cycle");

        repeat (2) @(posedge clk);
        @(negedge clk) rst = 0;
        checking = 1;
        // `op` is still held at OP_CMP for the half cycle before the first
        // driven transaction, so the comparator produces one extra result.
        push_expected(OP_CMP, 8'h00, 8'h00);

        directed_tests();

        $display("--- Random mixed operations ---");
        random_mixed(200);

        // Waveforms for the exhaustive phase would be enormous.
        $dumpoff;

        $display("--- Back-to-back throughput bursts ---");
        burst(OP_ADD, 500);
        burst(OP_SUB, 500);
        burst(OP_MUL, 500);
        burst(OP_CMP, 500);

        $display("--- Exhaustive 8x8 sweeps against the reference model ---");
        exhaustive(OP_ADD);
        exhaustive(OP_SUB);
        exhaustive(OP_MUL);
        exhaustive(OP_CMP);

        $dumpon;
        idle(4);
        @(posedge clk) #2;   // let the last issued compare retire

        $display("----------------------------------------");
        $display("Checked  add/sub : %0d", checks_add);
        $display("Checked  multiply: %0d", checks_mul);
        $display("Checked  compare : %0d", checks_cmp);
        $display("Coverage op counts: add=%0d sub=%0d mul=%0d cmp=%0d",
                 cov_op[0], cov_op[1], cov_op[2], cov_op[3]);
        $display("Coverage overflow=%0d zero-result=%0d gt=%0d lt=%0d eq=%0d",
                 cov_overflow_seen, cov_zero_result, cov_gt, cov_lt, cov_eq);
        $display("Tests passed: %0d", passed);
        $display("Tests failed: %0d", failed);

        if (add_q.size() != 0 || mul_q.size() != 0 || cmp_q.size() != 0)
            $error("scoreboard not empty: add=%0d mul=%0d cmp=%0d",
                   add_q.size(), mul_q.size(), cmp_q.size());

        if (failed != 0)
            $fatal(1, "fpu_pipe verification failed");

        $display("fpu_pipe verification passed"); 
        $finish;
    end

endmodule
