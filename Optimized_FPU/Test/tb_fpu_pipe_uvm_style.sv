// Layered, class-based SystemVerilog testbench for fpu_pipe.
//
// This file demonstrates the verification features that Icarus Verilog does
// NOT support: interfaces, clocking blocks, classes, mailboxes, constrained
// randomisation, covergroups and concurrent assertions. It needs a full
// SystemVerilog simulator (Questa/ModelSim, VCS, Xcelium, Riviera).
//
//     vlog -sv Optimized_FPU/Design/*.v Optimized_FPU/Test/tb_fpu_pipe_uvm_style.sv
//     vsim -c tb_fpu_pipe_uvm_style -do "run -all; quit"
//
// The Icarus-compatible version of the same checks is tb_fpu_pipe_sv.sv.
`timescale 1ns/1ps

// ======================================================================
// 1. INTERFACE - bundles the DUT pins, adds clocking blocks and assertions
// ======================================================================
interface fpu_if(input logic clk);

    logic       rst;
    logic [7:0] fp_a, fp_b;
    logic [1:0] op;

    logic [7:0] fp_result;
    logic       gt, lt, eq;
    logic       overflow, result_valid;
    logic       add_valid, mul_valid, cmp_valid;

    // Driver applies stimulus on the falling edge, well before the DUT samples.
    clocking drv_cb @(negedge clk);
        output rst, fp_a, fp_b, op;
    endclocking

    // Monitor samples on the rising edge, using the values captured by the
    // registers at that edge (no #1 delays and no race conditions).
    clocking mon_cb @(posedge clk);
        input fp_result, gt, lt, eq, overflow, result_valid;
        input add_valid, mul_valid, cmp_valid;
        input rst, fp_a, fp_b, op;
    endclocking

    modport DRV (clocking drv_cb);
    modport MON (clocking mon_cb);

    // ---------------- Concurrent assertions (SVA) ----------------
    default clocking mon_cb;
    default disable iff (rst);

    // The wrapper's valid flag must be the OR of the three unit flags.
    property p_valid_consistent;
        result_valid == (add_valid | mul_valid | cmp_valid);
    endproperty
    a_valid_consistent: assert property (p_valid_consistent)
        else $error("result_valid does not track the per-unit valid flags");

    // fp_result is a priority mux; two simultaneous results would be lost.
    property p_no_result_collision;
        !(add_valid && mul_valid);
    endproperty
    a_no_collision: assert property (p_no_result_collision)
        else $error("add and mul results collide on fp_result");

    // Exactly one of gt/lt/eq whenever a compare result is presented.
    property p_compare_onehot;
        cmp_valid |-> $onehot({gt, lt, eq});
    endproperty
    a_compare_onehot: assert property (p_compare_onehot)
        else $error("compare outputs are not one-hot");

    // Latency check: an add request must produce add_valid exactly 3 cycles later.
    property p_add_latency;
        (op inside {2'b00, 2'b01}) |=> ##2 add_valid;
    endproperty
    a_add_latency: assert property (p_add_latency)
        else $error("adder latency is not 3 cycles");

    // Outputs must never be unknown once reset is released.
    a_no_x: assert property (!$isunknown({result_valid, add_valid, mul_valid, cmp_valid}))
        else $error("valid flags went to X/Z");

endinterface


// ======================================================================
// 2. PACKAGE - types, reference model and the testbench classes
// ======================================================================
package fpu_tb_pkg;

    typedef enum logic [1:0] {
        OP_ADD = 2'b00,
        OP_SUB = 2'b01,
        OP_MUL = 2'b10,
        OP_CMP = 2'b11
    } op_e;

    // ------------------------------------------------------------------
    // 2a. Reference model (same algorithm as the RTL, written separately)
    // ------------------------------------------------------------------
    function automatic logic [2:0] lzc6(input logic [5:0] d);
        casez (d)
            6'b1?????: return 3'd0;
            6'b01????: return 3'd1;
            6'b001???: return 3'd2;
            6'b0001??: return 3'd3;
            6'b00001?: return 3'd4;
            6'b000001: return 3'd5;
            default:   return 3'd0;
        endcase
    endfunction

    function automatic void model_add(input  logic [7:0] a, b,
                                      output logic [7:0] result,
                                      output logic       ovf);
        logic       sign_a, sign_b, a_larger, sign_lg, sign_sm;
        logic       same, lg_ge, res_sign, all_zero, is_carry;
        logic [2:0] exp_a, exp_b, exp_diff, larger_exp, lz, left_shift, norm_exp;
        logic [4:0] mant_a, mant_b, smaller, shifted, mant_lg, norm_mant;
        logic [5:0] res, shifted_up;

        sign_a = a[7];  sign_b = b[7];
        exp_a  = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};

        a_larger   = (exp_a >= exp_b);
        exp_diff   = a_larger ? (exp_a - exp_b) : (exp_b - exp_a);
        larger_exp = a_larger ? exp_a : exp_b;
        smaller    = a_larger ? mant_b : mant_a;
        shifted    = smaller >> exp_diff;
        mant_lg    = a_larger ? mant_a : mant_b;
        sign_lg    = a_larger ? sign_a : sign_b;
        sign_sm    = a_larger ? sign_b : sign_a;

        same  = (sign_lg == sign_sm);
        lg_ge = (mant_lg >= shifted);
        res   = same ? ({1'b0, mant_lg} + {1'b0, shifted})
                     : (lg_ge ? ({1'b0, mant_lg} - {1'b0, shifted})
                              : ({1'b0, shifted} - {1'b0, mant_lg}));
        res_sign = same ? sign_lg : (lg_ge ? sign_lg : sign_sm);

        lz         = lzc6(res);
        all_zero   = (res == 6'b0);
        is_carry   = (lz == 3'd0);
        left_shift = is_carry ? 3'd0 : (lz - 3'd1);
        shifted_up = res << left_shift;

        ovf = 1'b0; norm_mant = 5'b0; norm_exp = 3'b0;

        if (all_zero) begin
            // zero
        end else if (is_carry) begin
            if (larger_exp == 3'b111) begin
                ovf = 1'b1; norm_mant = 5'b11111; norm_exp = 3'b111;
            end else begin
                norm_mant = res[5:1];
                norm_exp  = larger_exp + 3'd1;
            end
        end else if ({1'b0, larger_exp} > {1'b0, left_shift}) begin
            norm_mant = shifted_up[4:0];
            norm_exp  = larger_exp - left_shift;
        end

        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                 ? {res_sign, 7'b0}
                 : {res_sign, norm_exp, norm_mant[3:0]};
    endfunction

    function automatic void model_mul(input  logic [7:0] a, b,
                                      output logic [7:0] result,
                                      output logic       ovf);
        logic       zero_a, zero_b, either_zero, prod_shift, res_sign, final_sign;
        logic [2:0] exp_a, exp_b, norm_exp;
        logic [4:0] mant_a, mant_b, norm_mant;
        logic [9:0] product;
        logic [3:0] exp_sum, exp_adj, exp_result;

        exp_a  = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0);
        zero_b = (b[6:0] == 7'b0);

        res_sign    = a[7] ^ b[7];
        product     = mant_a * mant_b;
        prod_shift  = product[9];
        exp_sum     = {1'b0, exp_a} + {1'b0, exp_b};
        exp_adj     = exp_sum + {3'b0, prod_shift};
        either_zero = zero_a | zero_b;
        exp_result  = exp_adj - 4'd3;

        ovf = 1'b0; norm_mant = 5'b0; norm_exp = 3'b0;

        if (either_zero) begin
            // zero
        end else if (exp_adj > 4'd10) begin
            ovf = 1'b1; norm_mant = 5'b11111; norm_exp = 3'b111;
        end else if (exp_adj < 4'd4) begin
            // underflow
        end else begin
            norm_exp  = exp_result[2:0];
            norm_mant = prod_shift ? product[9:5] : product[8:4];
        end

        final_sign = either_zero ? 1'b0 : res_sign;
        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0)
                 ? {final_sign, 7'b0}
                 : {final_sign, norm_exp, norm_mant[3:0]};
    endfunction

    function automatic void model_cmp(input  logic [7:0] a, b,
                                      output logic       o_gt, o_lt, o_eq);
        logic       sign_a, sign_b, zero_a, zero_b;
        logic [2:0] exp_a, exp_b;
        logic [4:0] mant_a, mant_b;

        sign_a = a[7]; sign_b = b[7];
        exp_a  = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0);
        zero_b = (b[6:0] == 7'b0);

        o_gt = 0; o_lt = 0; o_eq = 0;

        if (zero_a && zero_b)      o_eq = 1;
        else if (zero_a)           if (sign_b) o_gt = 1; else o_lt = 1;
        else if (zero_b)           if (sign_a) o_lt = 1; else o_gt = 1;
        else if (sign_a != sign_b) if (sign_a) o_lt = 1; else o_gt = 1;
        else if (exp_a > exp_b)    if (sign_a) o_lt = 1; else o_gt = 1;
        else if (exp_a < exp_b)    if (sign_a) o_gt = 1; else o_lt = 1;
        else if (mant_a > mant_b)  if (sign_a) o_lt = 1; else o_gt = 1;
        else if (mant_a < mant_b)  if (sign_a) o_gt = 1; else o_lt = 1;
        else                       o_eq = 1;
    endfunction

    // ------------------------------------------------------------------
    // 2b. TRANSACTION - randomisable stimulus object with its own coverage
    // ------------------------------------------------------------------
    class fpu_txn;
        rand op_e        op;
        rand logic [7:0] a;
        rand logic [7:0] b;

        // Expected response, filled in by the scoreboard's reference model
        logic [7:0] exp_result;
        logic       exp_overflow, exp_gt, exp_lt, exp_eq;

        // ---- Constraints: bias the random stimulus toward corner cases ----
        constraint c_op_mix {
            op dist { OP_ADD := 35, OP_SUB := 25, OP_MUL := 25, OP_CMP := 15 };
        }

        constraint c_operand_mix {
            a dist { 8'h00           := 5,    // +zero
                     8'h80           := 5,    // -zero
                     [8'h70:8'h7F]   := 10,   // largest positive
                     [8'h01:8'h0F]   := 10,   // denormal-ish smallest
                     [8'h00:8'hFF]   := 70 };
            b dist { 8'h00           := 5,
                     8'h80           := 5,
                     [8'h70:8'h7F]   := 10,
                     [8'h01:8'h0F]   := 10,
                     [8'h00:8'hFF]   := 70 };
        }

        // ---- Functional coverage of the stimulus actually generated ----
        covergroup cg_stimulus;
            cp_op: coverpoint op {
                bins add = {OP_ADD};
                bins sub = {OP_SUB};
                bins mul = {OP_MUL};
                bins cmp = {OP_CMP};
            }
            cp_sign_a: coverpoint a[7] { bins pos = {0}; bins neg = {1}; }
            cp_sign_b: coverpoint b[7] { bins pos = {0}; bins neg = {1}; }
            cp_exp_a: coverpoint a[6:4] {
                bins zero_exp = {0};
                bins mid[]    = {[1:6]};
                bins max_exp  = {7};
            }
            cp_exp_b: coverpoint b[6:4] {
                bins zero_exp = {0};
                bins mid[]    = {[1:6]};
                bins max_exp  = {7};
            }
            // Every operation with every sign combination
            x_op_signs: cross cp_op, cp_sign_a, cp_sign_b;
            // Every operation at the exponent extremes
            x_op_exp:   cross cp_op, cp_exp_a, cp_exp_b;
        endgroup

        function new();
            cg_stimulus = new();
        endfunction

        function void sample_cov();
            cg_stimulus.sample();
        endfunction

        function string convert2string();
            return $sformatf("%s a=%b b=%b", op.name(), a, b);
        endfunction
    endclass

    // ------------------------------------------------------------------
    // 2c. GENERATOR - creates randomised transactions
    // ------------------------------------------------------------------
    class fpu_generator;
        mailbox #(fpu_txn) gen2drv;
        int unsigned num_txn;

        function new(mailbox #(fpu_txn) gen2drv, int unsigned num_txn = 500);
            this.gen2drv = gen2drv;
            this.num_txn = num_txn;
        endfunction

        task run();
            fpu_txn t;
            repeat (num_txn) begin
                t = new();
                if (!t.randomize())
                    $fatal(1, "randomization failed");
                t.sample_cov();
                gen2drv.put(t);
            end
        endtask

        // Directed corner cases appended after the random phase
        task run_directed();
            fpu_txn t;
            op_e        ops[$] = '{OP_ADD, OP_ADD, OP_SUB, OP_MUL, OP_MUL, OP_CMP, OP_CMP};
            logic [7:0] as[$]  = '{8'b0_011_0000, 8'b0_111_1111, 8'b0_100_1000,
                                   8'b0_011_0000, 8'b0_111_1111, 8'b0_100_0000, 8'b1_100_0000};
            logic [7:0] bs[$]  = '{8'b0_011_0000, 8'b0_111_1111, 8'b0_011_0000,
                                   8'b0_100_0000, 8'b0_111_1111, 8'b0_011_0000, 8'b0_011_0000};
            foreach (ops[i]) begin
                t = new();
                t.op = ops[i];
                t.a  = as[i];
                t.b  = bs[i];
                t.sample_cov();
                gen2drv.put(t);
            end
        endtask
    endclass

    // ------------------------------------------------------------------
    // 2d. DRIVER - turns transactions into pin wiggles via the clocking block
    // ------------------------------------------------------------------
    class fpu_driver;
        virtual fpu_if vif;
        mailbox #(fpu_txn) gen2drv;
        mailbox #(fpu_txn) drv2scb;

        function new(virtual fpu_if vif,
                     mailbox #(fpu_txn) gen2drv,
                     mailbox #(fpu_txn) drv2scb);
            this.vif     = vif;
            this.gen2drv = gen2drv;
            this.drv2scb = drv2scb;
        endfunction

        task reset();
            vif.drv_cb.rst  <= 1'b1;
            vif.drv_cb.op   <= OP_CMP;
            vif.drv_cb.fp_a <= 8'h00;
            vif.drv_cb.fp_b <= 8'h00;
            repeat (3) @(vif.drv_cb);
            vif.drv_cb.rst <= 1'b0;
            @(vif.drv_cb);
        endtask

        task run();
            fpu_txn t, idle;
            forever begin
                gen2drv.get(t);
                vif.drv_cb.op   <= t.op;
                vif.drv_cb.fp_a <= t.a;
                vif.drv_cb.fp_b <= t.b;
                drv2scb.put(t);
                @(vif.drv_cb);

                // Drain: the three units have different latencies, so idle
                // compares keep add and mul results from colliding.
                repeat (4) begin
                    idle = new();
                    idle.op = OP_CMP; idle.a = 8'h00; idle.b = 8'h00;
                    vif.drv_cb.op   <= OP_CMP;
                    vif.drv_cb.fp_a <= 8'h00;
                    vif.drv_cb.fp_b <= 8'h00;
                    drv2scb.put(idle);
                    @(vif.drv_cb);
                end
            end
        endtask
    endclass

    // ------------------------------------------------------------------
    // 2e. MONITOR - observes results and forwards them to the scoreboard
    // ------------------------------------------------------------------
    class fpu_result;
        op_e        unit;        // which pipeline produced it
        logic [7:0] result;
        logic       overflow, gt, lt, eq;
    endclass

    class fpu_monitor;
        virtual fpu_if vif;
        mailbox #(fpu_result) mon2scb_add, mon2scb_mul, mon2scb_cmp;

        function new(virtual fpu_if vif,
                     mailbox #(fpu_result) a,
                     mailbox #(fpu_result) m,
                     mailbox #(fpu_result) c);
            this.vif = vif;
            mon2scb_add = a; mon2scb_mul = m; mon2scb_cmp = c;
        endfunction

        task run();
            fpu_result r;
            forever begin
                @(vif.mon_cb);
                if (vif.mon_cb.rst) continue;

                if (vif.mon_cb.add_valid) begin
                    r = new();
                    r.unit = OP_ADD;
                    r.result = vif.mon_cb.fp_result;
                    r.overflow = vif.mon_cb.overflow;
                    mon2scb_add.put(r);
                end
                if (vif.mon_cb.mul_valid) begin
                    r = new();
                    r.unit = OP_MUL;
                    r.result = vif.mon_cb.fp_result;
                    r.overflow = vif.mon_cb.overflow;
                    mon2scb_mul.put(r);
                end
                if (vif.mon_cb.cmp_valid) begin
                    r = new();
                    r.unit = OP_CMP;
                    r.gt = vif.mon_cb.gt;
                    r.lt = vif.mon_cb.lt;
                    r.eq = vif.mon_cb.eq;
                    mon2scb_cmp.put(r);
                end
            end
        endtask
    endclass

    // ------------------------------------------------------------------
    // 2f. SCOREBOARD - predicts with the model, compares with the monitor
    // ------------------------------------------------------------------
    class fpu_scoreboard;
        mailbox #(fpu_txn)    drv2scb;
        mailbox #(fpu_result) mon2scb_add, mon2scb_mul, mon2scb_cmp;

        // Queues hold in-flight expectations, one per pipeline
        fpu_txn add_q[$], mul_q[$], cmp_q[$];

        int passed, failed;

        function new(mailbox #(fpu_txn) d,
                     mailbox #(fpu_result) a,
                     mailbox #(fpu_result) m,
                     mailbox #(fpu_result) c);
            drv2scb = d; mon2scb_add = a; mon2scb_mul = m; mon2scb_cmp = c;
        endfunction

        task predict();
            fpu_txn t;
            logic [7:0] b_eff;
            forever begin
                drv2scb.get(t);
                case (t.op)
                    OP_ADD: begin model_add(t.a, t.b, t.exp_result, t.exp_overflow);
                                  add_q.push_back(t); end
                    OP_SUB: begin b_eff = {~t.b[7], t.b[6:0]};
                                  model_add(t.a, b_eff, t.exp_result, t.exp_overflow);
                                  add_q.push_back(t); end
                    OP_MUL: begin model_mul(t.a, t.b, t.exp_result, t.exp_overflow);
                                  mul_q.push_back(t); end
                    OP_CMP: begin model_cmp(t.a, t.b, t.exp_gt, t.exp_lt, t.exp_eq);
                                  cmp_q.push_back(t); end
                endcase
            end
        endtask

        task compare_arith(mailbox #(fpu_result) mbx, ref fpu_txn q[$]);
            fpu_result r;
            fpu_txn    t;
            forever begin
                mbx.get(r);
                if (q.size() == 0) begin
                    failed++;
                    $error("result with no pending expectation");
                    continue;
                end
                t = q.pop_front();
                if (r.result === t.exp_result && r.overflow === t.exp_overflow)
                    passed++;
                else begin
                    failed++;
                    $error("MISMATCH %s expected result=%b ovf=%b got result=%b ovf=%b",
                           t.convert2string(), t.exp_result, t.exp_overflow,
                           r.result, r.overflow);
                end
            end
        endtask

        task compare_cmp();
            fpu_result r;
            fpu_txn    t;
            forever begin
                mon2scb_cmp.get(r);
                if (cmp_q.size() == 0) begin
                    failed++;
                    $error("compare result with no pending expectation");
                    continue;
                end
                t = cmp_q.pop_front();
                if (r.gt === t.exp_gt && r.lt === t.exp_lt && r.eq === t.exp_eq)
                    passed++;
                else begin
                    failed++;
                    $error("MISMATCH %s expected gt=%b lt=%b eq=%b got gt=%b lt=%b eq=%b",
                           t.convert2string(), t.exp_gt, t.exp_lt, t.exp_eq,
                           r.gt, r.lt, r.eq);
                end
            end
        endtask

        task run();
            fork
                predict();
                compare_arith(mon2scb_add, add_q);
                compare_arith(mon2scb_mul, mul_q);
                compare_cmp();
            join_none
        endtask

        function void report();
            $display("----------------------------------------");
            $display("Scoreboard passed: %0d", passed);
            $display("Scoreboard failed: %0d", failed);
            if (add_q.size() || mul_q.size() || cmp_q.size())
                $display("WARNING: in-flight expectations left: add=%0d mul=%0d cmp=%0d",
                         add_q.size(), mul_q.size(), cmp_q.size());
            if (failed != 0) $fatal(1, "fpu_pipe verification failed");
            else             $display("fpu_pipe verification passed");
        endfunction
    endclass

    // ------------------------------------------------------------------
    // 2g. ENVIRONMENT - wires the components together
    // ------------------------------------------------------------------
    class fpu_env;
        virtual fpu_if vif;

        fpu_generator  gen;
        fpu_driver     drv;
        fpu_monitor    mon;
        fpu_scoreboard scb;

        mailbox #(fpu_txn)    gen2drv, drv2scb;
        mailbox #(fpu_result) mon2scb_add, mon2scb_mul, mon2scb_cmp;

        function new(virtual fpu_if vif, int unsigned num_txn = 500);
            this.vif    = vif;
            gen2drv     = new();
            drv2scb     = new();
            mon2scb_add = new();
            mon2scb_mul = new();
            mon2scb_cmp = new();

            gen = new(gen2drv, num_txn);
            drv = new(vif, gen2drv, drv2scb);
            mon = new(vif, mon2scb_add, mon2scb_mul, mon2scb_cmp);
            scb = new(drv2scb, mon2scb_add, mon2scb_mul, mon2scb_cmp);
        endfunction

        task run();
            drv.reset();
            fork
                drv.run();
                mon.run();
            join_none
            scb.run();

            gen.run_directed();
            gen.run();

            // let the deepest pipeline drain
            repeat (20) @(vif.drv_cb);
            scb.report();
        endtask
    endclass

endpackage


// ======================================================================
// 3. TOP MODULE - clock, interface instance, DUT, test
// ======================================================================
module tb_fpu_pipe_uvm_style;
    import fpu_tb_pkg::*;

    logic clk = 0;
    always #5 clk = ~clk;

    fpu_if vif(clk);

    fpu_pipe dut (
        .clk(clk),
        .rst(vif.rst),
        .fp_a(vif.fp_a), .fp_b(vif.fp_b), .op(vif.op),
        .fp_result(vif.fp_result),
        .gt(vif.gt), .lt(vif.lt), .eq(vif.eq),
        .overflow(vif.overflow), .result_valid(vif.result_valid),
        .add_valid(vif.add_valid), .mul_valid(vif.mul_valid), .cmp_valid(vif.cmp_valid)
    );

    fpu_env env;

    initial begin
        $dumpfile("Optimized_FPU/Output/fpu_pipe_uvm_style.vcd");
        $dumpvars(0, tb_fpu_pipe_uvm_style);

        $display("=== Class-based SystemVerilog verification of fpu_pipe ===");
        env = new(vif, 1000);
        env.run();
        $finish;
    end

    // Safety net so a hung handshake cannot run forever
    initial begin
        #2_000_000;
        $fatal(1, "global timeout");
    end

endmodule
