// Real-UVM verification testbench for fpu_pipe.
// Requires a simulator that provides IEEE UVM, such as Questa, VCS, Xcelium,
// or Riviera. It is not supported by Icarus Verilog.
`timescale 1ns/1ps

interface fpu_uvm_if(input logic clk);
    logic       rst;
    logic [7:0] fp_a, fp_b;
    logic [1:0] op;
    logic [7:0] fp_result;
    logic       gt, lt, eq, overflow;
    logic       result_valid, add_valid, mul_valid, cmp_valid;

    clocking drv_cb @(negedge clk);
        output rst, fp_a, fp_b, op;
    endclocking

    clocking mon_cb @(posedge clk);
        input rst, fp_result, gt, lt, eq, overflow;
        input result_valid, add_valid, mul_valid, cmp_valid;
    endclocking
endinterface

package fpu_uvm_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `uvm_analysis_imp_decl(_add)
    `uvm_analysis_imp_decl(_mul)
    `uvm_analysis_imp_decl(_cmp)

    typedef enum logic [1:0] {
        OP_ADD = 2'b00,
        OP_SUB = 2'b01,
        OP_MUL = 2'b10,
        OP_CMP = 2'b11
    } op_e;

    function automatic logic [2:0] lzc6(input logic [5:0] data);
        casez (data)
            6'b1?????: return 3'd0;
            6'b01????: return 3'd1;
            6'b001???: return 3'd2;
            6'b0001??: return 3'd3;
            6'b00001?: return 3'd4;
            6'b000001: return 3'd5;
            default:   return 3'd0;
        endcase
    endfunction

    function automatic void model_add(input logic [7:0] a, b,
                                      output logic [7:0] result,
                                      output logic ovf);
        logic sign_a, sign_b, a_larger, sign_lg, sign_sm;
        logic same, lg_ge, res_sign, all_zero, is_carry;
        logic [2:0] exp_a, exp_b, exp_diff, larger_exp, lz, left_shift, norm_exp;
        logic [4:0] mant_a, mant_b, smaller, shifted, mant_lg, norm_mant;
        logic [5:0] res, shifted_up;

        sign_a = a[7]; sign_b = b[7];
        exp_a = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        a_larger = (exp_a >= exp_b);
        exp_diff = a_larger ? (exp_a - exp_b) : (exp_b - exp_a);
        larger_exp = a_larger ? exp_a : exp_b;
        smaller = a_larger ? mant_b : mant_a;
        shifted = smaller >> exp_diff;
        mant_lg = a_larger ? mant_a : mant_b;
        sign_lg = a_larger ? sign_a : sign_b;
        sign_sm = a_larger ? sign_b : sign_a;
        same = (sign_lg == sign_sm);
        lg_ge = (mant_lg >= shifted);
        res = same ? ({1'b0, mant_lg} + {1'b0, shifted}) :
              (lg_ge ? ({1'b0, mant_lg} - {1'b0, shifted}) :
                       ({1'b0, shifted} - {1'b0, mant_lg}));
        res_sign = same ? sign_lg : (lg_ge ? sign_lg : sign_sm);
        lz = lzc6(res);
        all_zero = (res == 6'b0);
        is_carry = (lz == 3'd0);
        left_shift = is_carry ? 3'd0 : (lz - 3'd1);
        shifted_up = res << left_shift;
        ovf = 1'b0; norm_mant = 5'b0; norm_exp = 3'b0;

        if (all_zero) begin
        end else if (is_carry) begin
            if (larger_exp == 3'b111) begin
                ovf = 1'b1; norm_mant = 5'b11111; norm_exp = 3'b111;
            end else begin
                norm_mant = res[5:1]; norm_exp = larger_exp + 3'd1;
            end
        end else if ({1'b0, larger_exp} > {1'b0, left_shift}) begin
            norm_mant = shifted_up[4:0]; norm_exp = larger_exp - left_shift;
        end

        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0) ?
                 {res_sign, 7'b0} : {res_sign, norm_exp, norm_mant[3:0]};
    endfunction

    function automatic void model_mul(input logic [7:0] a, b,
                                      output logic [7:0] result,
                                      output logic ovf);
        logic zero_a, zero_b, either_zero, prod_shift, res_sign, final_sign;
        logic [2:0] exp_a, exp_b, norm_exp;
        logic [4:0] mant_a, mant_b, norm_mant;
        logic [9:0] product;
        logic [3:0] exp_sum, exp_adj, exp_result;

        exp_a = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0); zero_b = (b[6:0] == 7'b0);
        res_sign = a[7] ^ b[7];
        product = mant_a * mant_b;
        prod_shift = product[9];
        exp_sum = {1'b0, exp_a} + {1'b0, exp_b};
        exp_adj = exp_sum + {3'b0, prod_shift};
        either_zero = zero_a | zero_b;
        exp_result = exp_adj - 4'd3;
        ovf = 1'b0; norm_mant = 5'b0; norm_exp = 3'b0;

        if (either_zero) begin
        end else if (exp_adj > 4'd10) begin
            ovf = 1'b1; norm_mant = 5'b11111; norm_exp = 3'b111;
        end else if (exp_adj < 4'd4) begin
        end else begin
            norm_exp = exp_result[2:0];
            norm_mant = prod_shift ? product[9:5] : product[8:4];
        end

        final_sign = either_zero ? 1'b0 : res_sign;
        result = (norm_exp == 3'b0 && norm_mant[3:0] == 4'b0) ?
                 {final_sign, 7'b0} : {final_sign, norm_exp, norm_mant[3:0]};
    endfunction

    function automatic void model_cmp(input logic [7:0] a, b,
                                      output logic o_gt, o_lt, o_eq);
        logic sign_a, sign_b, zero_a, zero_b;
        logic [2:0] exp_a, exp_b;
        logic [4:0] mant_a, mant_b;

        sign_a = a[7]; sign_b = b[7];
        exp_a = a[6:4]; exp_b = b[6:4];
        mant_a = (exp_a == 0) ? {1'b0, a[3:0]} : {1'b1, a[3:0]};
        mant_b = (exp_b == 0) ? {1'b0, b[3:0]} : {1'b1, b[3:0]};
        zero_a = (a[6:0] == 7'b0); zero_b = (b[6:0] == 7'b0);
        o_gt = 0; o_lt = 0; o_eq = 0;

        if (zero_a && zero_b) o_eq = 1;
        else if (zero_a) if (sign_b) o_gt = 1; else o_lt = 1;
        else if (zero_b) if (sign_a) o_lt = 1; else o_gt = 1;
        else if (sign_a != sign_b) if (sign_a) o_lt = 1; else o_gt = 1;
        else if (exp_a > exp_b) if (sign_a) o_lt = 1; else o_gt = 1;
        else if (exp_a < exp_b) if (sign_a) o_gt = 1; else o_lt = 1;
        else if (mant_a > mant_b) if (sign_a) o_lt = 1; else o_gt = 1;
        else if (mant_a < mant_b) if (sign_a) o_gt = 1; else o_lt = 1;
        else o_eq = 1;
    endfunction

    class fpu_item extends uvm_sequence_item;
        rand op_e op;
        rand logic [7:0] a, b;
        logic [7:0] exp_result;
        logic exp_overflow, exp_gt, exp_lt, exp_eq;

        constraint c_op_mix {
            op dist { OP_ADD := 35, OP_SUB := 25, OP_MUL := 25, OP_CMP := 15 };
        }

        constraint c_operand_mix {
            a dist { 8'h00 := 5, 8'h80 := 5, [8'h70:8'h7f] := 10,
                     [8'h01:8'h0f] := 10, [8'h00:8'hff] := 70 };
            b dist { 8'h00 := 5, 8'h80 := 5, [8'h70:8'h7f] := 10,
                     [8'h01:8'h0f] := 10, [8'h00:8'hff] := 70 };
        }

        `uvm_object_utils_begin(fpu_item)
            `uvm_field_enum(op_e, op, UVM_DEFAULT)
            `uvm_field_int(a, UVM_DEFAULT)
            `uvm_field_int(b, UVM_DEFAULT)
            `uvm_field_int(exp_result, UVM_DEFAULT)
            `uvm_field_int(exp_overflow, UVM_DEFAULT)
            `uvm_field_int(exp_gt, UVM_DEFAULT)
            `uvm_field_int(exp_lt, UVM_DEFAULT)
            `uvm_field_int(exp_eq, UVM_DEFAULT)
        `uvm_object_utils_end

        function new(string name = "fpu_item");
            super.new(name);
        endfunction
    endclass

    class fpu_result extends uvm_sequence_item;
        op_e unit;
        logic [7:0] result;
        logic overflow, gt, lt, eq;

        `uvm_object_utils_begin(fpu_result)
            `uvm_field_enum(op_e, unit, UVM_DEFAULT)
            `uvm_field_int(result, UVM_DEFAULT)
            `uvm_field_int(overflow, UVM_DEFAULT)
            `uvm_field_int(gt, UVM_DEFAULT)
            `uvm_field_int(lt, UVM_DEFAULT)
            `uvm_field_int(eq, UVM_DEFAULT)
        `uvm_object_utils_end

        function new(string name = "fpu_result");
            super.new(name);
        endfunction
    endclass

    class fpu_sequence extends uvm_sequence #(fpu_item);
        int unsigned num_random = 100;

        `uvm_object_utils(fpu_sequence)

        function new(string name = "fpu_sequence");
            super.new(name);
        endfunction

        task send_directed(op_e op, logic [7:0] a, logic [7:0] b);
            fpu_item request = fpu_item::type_id::create("directed_request");
            start_item(request);
            request.op = op; request.a = a; request.b = b;
            finish_item(request);
        endtask

        virtual task body();
            fpu_item request;

            send_directed(OP_ADD, 8'b0_011_0000, 8'b0_011_0000);
            send_directed(OP_ADD, 8'b0_111_1111, 8'b0_111_1111);
            send_directed(OP_SUB, 8'b0_100_1000, 8'b0_011_0000);
            send_directed(OP_MUL, 8'b0_011_0000, 8'b0_100_0000);
            send_directed(OP_MUL, 8'b0_111_1111, 8'b0_111_1111);
            send_directed(OP_CMP, 8'b0_100_0000, 8'b0_011_0000);
            send_directed(OP_CMP, 8'b1_100_0000, 8'b0_011_0000);

            repeat (num_random) begin
                request = fpu_item::type_id::create("random_request");
                start_item(request);
                if (!request.randomize())
                    `uvm_fatal("RAND", "FPU transaction randomization failed")
                finish_item(request);
            end
        endtask
    endclass

    class fpu_sequencer extends uvm_sequencer #(fpu_item);
        `uvm_component_utils(fpu_sequencer)

        function new(string name = "fpu_sequencer", uvm_component parent = null);
            super.new(name, parent);
        endfunction
    endclass

    class fpu_driver extends uvm_driver #(fpu_item);
        virtual fpu_uvm_if vif;
        uvm_analysis_port #(fpu_item) request_ap;

        `uvm_component_utils(fpu_driver)

        function new(string name = "fpu_driver", uvm_component parent = null);
            super.new(name, parent);
            request_ap = new("request_ap", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual fpu_uvm_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Driver did not receive the virtual interface")
        endfunction

        task reset_dut();
            vif.drv_cb.rst <= 1'b1;
            vif.drv_cb.op <= OP_CMP;
            vif.drv_cb.fp_a <= '0;
            vif.drv_cb.fp_b <= '0;
            repeat (3) @(vif.drv_cb);
            vif.drv_cb.rst <= 1'b0;
            @(vif.drv_cb);
        endtask

        task drive_item(fpu_item request);
            vif.drv_cb.op <= request.op;
            vif.drv_cb.fp_a <= request.a;
            vif.drv_cb.fp_b <= request.b;
            request_ap.write(request);
            @(vif.drv_cb);
        endtask

        task drive_drain();
            fpu_item idle;
            repeat (4) begin
                idle = fpu_item::type_id::create("drain_compare");
                idle.op = OP_CMP; idle.a = 8'h00; idle.b = 8'h00;
                drive_item(idle);
            end
        endtask

        task run_phase(uvm_phase phase);
            fpu_item request;
            reset_dut();
            forever begin
                seq_item_port.get_next_item(request);
                drive_item(request);
                drive_drain();
                seq_item_port.item_done();
            end
        endtask
    endclass

    class fpu_monitor extends uvm_monitor;
        virtual fpu_uvm_if vif;
        uvm_analysis_port #(fpu_result) add_ap, mul_ap, cmp_ap;

        `uvm_component_utils(fpu_monitor)

        function new(string name = "fpu_monitor", uvm_component parent = null);
            super.new(name, parent);
            add_ap = new("add_ap", this);
            mul_ap = new("mul_ap", this);
            cmp_ap = new("cmp_ap", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual fpu_uvm_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Monitor did not receive the virtual interface")
        endfunction

        task run_phase(uvm_phase phase);
            fpu_result response;
            forever begin
                @(vif.mon_cb);
                if (vif.mon_cb.rst)
                    continue;
                if (vif.mon_cb.add_valid) begin
                    response = fpu_result::type_id::create("add_response");
                    response.unit = OP_ADD;
                    response.result = vif.mon_cb.fp_result;
                    response.overflow = vif.mon_cb.overflow;
                    add_ap.write(response);
                end
                if (vif.mon_cb.mul_valid) begin
                    response = fpu_result::type_id::create("mul_response");
                    response.unit = OP_MUL;
                    response.result = vif.mon_cb.fp_result;
                    response.overflow = vif.mon_cb.overflow;
                    mul_ap.write(response);
                end
                if (vif.mon_cb.cmp_valid) begin
                    response = fpu_result::type_id::create("cmp_response");
                    response.unit = OP_CMP;
                    response.gt = vif.mon_cb.gt;
                    response.lt = vif.mon_cb.lt;
                    response.eq = vif.mon_cb.eq;
                    cmp_ap.write(response);
                end
            end
        endtask
    endclass

    class fpu_scoreboard extends uvm_component;
        uvm_analysis_imp #(fpu_item, fpu_scoreboard) request_imp;
        uvm_analysis_imp_add #(fpu_result, fpu_scoreboard) add_imp;
        uvm_analysis_imp_mul #(fpu_result, fpu_scoreboard) mul_imp;
        uvm_analysis_imp_cmp #(fpu_result, fpu_scoreboard) cmp_imp;
        fpu_item add_q[$], mul_q[$], cmp_q[$];
        int unsigned passed, failed;

        `uvm_component_utils(fpu_scoreboard)

        function new(string name = "fpu_scoreboard", uvm_component parent = null);
            super.new(name, parent);
            request_imp = new("request_imp", this);
            add_imp = new("add_imp", this);
            mul_imp = new("mul_imp", this);
            cmp_imp = new("cmp_imp", this);
        endfunction

        function void write(fpu_item request);
            logic [7:0] b_eff;
            case (request.op)
                OP_ADD: begin
                    model_add(request.a, request.b, request.exp_result, request.exp_overflow);
                    add_q.push_back(request);
                end
                OP_SUB: begin
                    b_eff = {~request.b[7], request.b[6:0]};
                    model_add(request.a, b_eff, request.exp_result, request.exp_overflow);
                    add_q.push_back(request);
                end
                OP_MUL: begin
                    model_mul(request.a, request.b, request.exp_result, request.exp_overflow);
                    mul_q.push_back(request);
                end
                OP_CMP: begin
                    model_cmp(request.a, request.b, request.exp_gt, request.exp_lt, request.exp_eq);
                    cmp_q.push_back(request);
                end
            endcase
        endfunction

        function void write_add(fpu_result response);
            fpu_item expected;
            if (add_q.size() == 0) begin
                failed++;
                `uvm_error("SCB", "Add/subtract result arrived without an expectation")
                return;
            end
            expected = add_q.pop_front();
            if (response.result === expected.exp_result && response.overflow === expected.exp_overflow)
                passed++;
            else begin
                failed++;
                `uvm_error("SCB", $sformatf("ADD/SUB mismatch: op=%s a=%h b=%h expected=%h ovf=%b got=%h ovf=%b",
                           expected.op.name(), expected.a, expected.b, expected.exp_result,
                           expected.exp_overflow, response.result, response.overflow))
            end
        endfunction

        function void write_mul(fpu_result response);
            fpu_item expected;
            if (mul_q.size() == 0) begin
                failed++;
                `uvm_error("SCB", "Multiply result arrived without an expectation")
                return;
            end
            expected = mul_q.pop_front();
            if (response.result === expected.exp_result && response.overflow === expected.exp_overflow)
                passed++;
            else begin
                failed++;
                `uvm_error("SCB", $sformatf("MUL mismatch: a=%h b=%h expected=%h ovf=%b got=%h ovf=%b",
                           expected.a, expected.b, expected.exp_result, expected.exp_overflow,
                           response.result, response.overflow))
            end
        endfunction

        function void write_cmp(fpu_result response);
            fpu_item expected;
            if (cmp_q.size() == 0) begin
                failed++;
                `uvm_error("SCB", "Compare result arrived without an expectation")
                return;
            end
            expected = cmp_q.pop_front();
            if (response.gt === expected.exp_gt && response.lt === expected.exp_lt &&
                response.eq === expected.exp_eq)
                passed++;
            else begin
                failed++;
                `uvm_error("SCB", $sformatf("CMP mismatch: a=%h b=%h expected gt/lt/eq=%b/%b/%b got=%b/%b/%b",
                           expected.a, expected.b, expected.exp_gt, expected.exp_lt, expected.exp_eq,
                           response.gt, response.lt, response.eq))
            end
        endfunction

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SCB", $sformatf("Scoreboard passed=%0d failed=%0d", passed, failed), UVM_NONE)
            if (add_q.size() || mul_q.size() || cmp_q.size())
                `uvm_error("SCB", $sformatf("Unmatched expectations: add=%0d mul=%0d cmp=%0d",
                           add_q.size(), mul_q.size(), cmp_q.size()))
            if (failed != 0)
                `uvm_error("SCB", "fpu_pipe UVM verification failed")
        endfunction
    endclass

    class fpu_coverage extends uvm_subscriber #(fpu_item);
        op_e sampled_op;
        logic [7:0] sampled_a, sampled_b;

        covergroup stimulus_cg;
            cp_op: coverpoint sampled_op {
                bins add = {OP_ADD}; bins sub = {OP_SUB};
                bins mul = {OP_MUL}; bins cmp = {OP_CMP};
            }
            cp_sign_a: coverpoint sampled_a[7] { bins pos = {0}; bins neg = {1}; }
            cp_sign_b: coverpoint sampled_b[7] { bins pos = {0}; bins neg = {1}; }
            cp_exp_a: coverpoint sampled_a[6:4] {
                bins zero_exp = {0}; bins mid[] = {[1:6]}; bins max_exp = {7};
            }
            cp_exp_b: coverpoint sampled_b[6:4] {
                bins zero_exp = {0}; bins mid[] = {[1:6]}; bins max_exp = {7};
            }
            x_op_signs: cross cp_op, cp_sign_a, cp_sign_b;
            x_op_exp: cross cp_op, cp_exp_a, cp_exp_b;
        endgroup

        `uvm_component_utils(fpu_coverage)

        function new(string name = "fpu_coverage", uvm_component parent = null);
            super.new(name, parent);
            stimulus_cg = new();
        endfunction

        function void write(fpu_item request);
            sampled_op = request.op;
            sampled_a = request.a;
            sampled_b = request.b;
            stimulus_cg.sample();
        endfunction
    endclass

    class fpu_agent extends uvm_agent;
        fpu_sequencer seqr;
        fpu_driver drv;
        fpu_monitor mon;

        `uvm_component_utils(fpu_agent)

        function new(string name = "fpu_agent", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            seqr = fpu_sequencer::type_id::create("seqr", this);
            drv = fpu_driver::type_id::create("drv", this);
            mon = fpu_monitor::type_id::create("mon", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            drv.seq_item_port.connect(seqr.seq_item_export);
        endfunction
    endclass

    class fpu_env extends uvm_env;
        fpu_agent agent;
        fpu_scoreboard scb;
        fpu_coverage cov;

        `uvm_component_utils(fpu_env)

        function new(string name = "fpu_env", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            agent = fpu_agent::type_id::create("agent", this);
            scb = fpu_scoreboard::type_id::create("scb", this);
            cov = fpu_coverage::type_id::create("cov", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            agent.drv.request_ap.connect(scb.request_imp);
            agent.drv.request_ap.connect(cov.analysis_export);
            agent.mon.add_ap.connect(scb.add_imp);
            agent.mon.mul_ap.connect(scb.mul_imp);
            agent.mon.cmp_ap.connect(scb.cmp_imp);
        endfunction
    endclass

    class fpu_test extends uvm_test;
        fpu_env env;
        virtual fpu_uvm_if vif;

        `uvm_component_utils(fpu_test)

        function new(string name = "fpu_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual fpu_uvm_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Test did not receive the virtual interface")
            uvm_config_db#(virtual fpu_uvm_if)::set(this, "env.agent.*", "vif", vif);
            env = fpu_env::type_id::create("env", this);
        endfunction

        task run_phase(uvm_phase phase);
            fpu_sequence sequence;
            phase.raise_objection(this);
            sequence = fpu_sequence::type_id::create("sequence");
            sequence.start(env.agent.seqr);
            repeat (4) @(vif.drv_cb);
            phase.drop_objection(this);
        endtask
    endclass
endpackage

module tb_fpu_pipe_uvm;
    import uvm_pkg::*;
    import fpu_uvm_pkg::*;

    logic clk = 0;
    always #5 clk = ~clk;

    fpu_uvm_if vif(clk);

    fpu_pipe dut (
        .clk(clk), .rst(vif.rst),
        .fp_a(vif.fp_a), .fp_b(vif.fp_b), .op(vif.op),
        .fp_result(vif.fp_result), .gt(vif.gt), .lt(vif.lt), .eq(vif.eq),
        .overflow(vif.overflow), .result_valid(vif.result_valid),
        .add_valid(vif.add_valid), .mul_valid(vif.mul_valid), .cmp_valid(vif.cmp_valid)
    );

    initial begin
        $dumpfile("Optimized_FPU/Output/fpu_pipe_uvm.vcd");
        $dumpvars(0, tb_fpu_pipe_uvm);
        uvm_config_db#(virtual fpu_uvm_if)::set(null, "uvm_test_top", "vif", vif);
        run_test("fpu_test");
    end
endmodule