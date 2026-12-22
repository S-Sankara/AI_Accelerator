
`timescale 1ns/1ps
// Pins of the accelerator, plus a small back door into its two memories.
// The RTL has no write port on its SRAMs, so the testbench loads them directly.
interface accel_if #(parameter int DW = 8, parameter int SIZE = 4) (input logic clk);
    logic                    rst_n;
    logic                    start;
    logic                    done;
    logic [2*DW*SIZE-1:0]    result;

    // Back door: tb_top copies bd_* into the RAMs when bd_load is high,
    // and mirrors what the RAMs really hold onto mem_*.
    logic                    bd_load;
    logic [DW*SIZE*SIZE-1:0] bd_weights;
    logic [DW*SIZE-1:0]      bd_inputs;
    logic [DW*SIZE*SIZE-1:0] mem_weights;
    logic [DW*SIZE-1:0]      mem_inputs;

    clocking drv_cb @(posedge clk);
        default input #1step output #1;
        output rst_n, start, bd_load, bd_weights, bd_inputs;
        input  done;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step;
        input rst_n, start, done, result, mem_weights, mem_inputs;
    endclocking
endinterface

`timescale 1ns/1ps
package accel_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

// One matrix-vector multiplication: result[c] = sum over r of weight[r][c] * x[r]
class accel_item extends uvm_sequence_item;
    // Stimulus
    rand bit [7:0]    weight[16];      // weight[r*4 + c]
    rand bit [7:0]    x[4];
    rand int unsigned gap;             // idle cycles before this operation
    rand int unsigned busy_start;      // extra cycles start stays high while busy
    rand int unsigned reset_after;     // 0 = no reset, N = reset N cycles after start

    // Observed by the monitor
    bit [15:0]        result[4];
    bit               aborted;         // a reset ended the operation early
    bit               saw_busy_start;

    constraint c_gap   { gap inside {[0:6]}; }
    constraint c_busy  { busy_start inside {[0:9]}; }
    constraint c_reset { soft reset_after == 0; }

    `uvm_object_utils(accel_item)

    function new(string name = "accel_item");
        super.new(name);
    endfunction

    // Reference model at full precision. The hardware keeps the low 16 bits.
    function int unsigned full_sum(int c);
        full_sum = 0;
        for (int r = 0; r < 4; r++) full_sum += int'(weight[r*4 + c]) * int'(x[r]);
    endfunction

    function string convert2string();
        return $sformatf("x=%p weight=%p result=%p", x, weight, result);
    endfunction
endclass

// Random data with random gaps and extra start pulses.
class accel_random_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_random_seq)
    int unsigned count = 200;

    function new(string name = "accel_random_seq");
        super.new(name);
    endfunction

    task body();
        repeat (count) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize()) `uvm_fatal("RAND", "randomize failed")
            finish_item(req);
        end
    endtask
endclass

// Directed data: identity weights, then every 0 / 1 / 255 fill combination.
class accel_corner_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_corner_seq)

    function new(string name = "accel_corner_seq");
        super.new(name);
    endfunction

    task body();
        bit [7:0] fills[3] = '{8'd0, 8'd1, 8'd255};

        req = accel_item::type_id::create("req");
        start_item(req);
        foreach (req.weight[i]) req.weight[i] = (i % 5 == 0) ? 1 : 0;
        foreach (req.x[r])      req.x[r]      = 8'(5 + r);
        finish_item(req);

        foreach (fills[w]) foreach (fills[v]) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            foreach (req.weight[i]) req.weight[i] = fills[w];
            foreach (req.x[r])      req.x[r]      = fills[v];
            finish_item(req);
        end
    endtask
endclass

// Resets in the middle of an operation, each followed by a normal operation.
class accel_reset_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_reset_seq)

    function new(string name = "accel_reset_seq");
        super.new(name);
    endfunction

    task body();
        for (int n = 1; n <= 9; n++) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize() with { reset_after == n; busy_start == 0; })
                `uvm_fatal("RAND", "randomize failed")
            finish_item(req);

            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize()) `uvm_fatal("RAND", "randomize failed")
            finish_item(req);
        end
    endtask
endclass

class accel_driver extends uvm_driver #(accel_item);
    `uvm_component_utils(accel_driver)
    virtual accel_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual accel_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "accel_if was not set in the config_db")
    endfunction

    task run_phase(uvm_phase phase);
        vif.drv_cb.start   <= 0;
        vif.drv_cb.bd_load <= 0;
        pulse_reset();
        forever begin
            seq_item_port.get_next_item(req);
            drive(req);
            seq_item_port.item_done();
        end
    endtask

    task pulse_reset();
        vif.drv_cb.rst_n <= 0;
        repeat (3) @(vif.drv_cb);
        vif.drv_cb.rst_n <= 1;
        @(vif.drv_cb);
    endtask

    task drive(accel_item it);
        repeat (it.gap) @(vif.drv_cb);

        // Fill both memories
        for (int i = 0; i < 16; i++) vif.drv_cb.bd_weights[i*8 +: 8] <= it.weight[i];
        for (int r = 0; r < 4; r++)  vif.drv_cb.bd_inputs[r*8 +: 8]  <= it.x[r];
        vif.drv_cb.bd_load <= 1;
        @(vif.drv_cb);
        vif.drv_cb.bd_load <= 0;

        // Start, optionally keeping start high while the design is busy
        vif.drv_cb.start <= 1;
        repeat (1 + it.busy_start) @(vif.drv_cb);
        vif.drv_cb.start <= 0;

        if (it.reset_after != 0) begin
            repeat (it.reset_after) @(vif.drv_cb);
            pulse_reset();
        end else begin
            wait_done();
        end
    endtask

    task wait_done();
        for (int i = 0; i < 100; i++) begin
            @(vif.drv_cb);
            if (vif.drv_cb.done) return;
        end
        `uvm_fatal("TIMEOUT", "done was not seen within 100 cycles of start")
    endtask
endclass

// Watches the pins only. It does not know what the driver intended.
class accel_monitor extends uvm_monitor;
    `uvm_component_utils(accel_monitor)
    virtual accel_if vif;
    uvm_analysis_port #(accel_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual accel_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "accel_if was not set in the config_db")
    endfunction

    task run_phase(uvm_phase phase);
        accel_item it;                       // null while the design is idle
        int unsigned idle = 0;

        forever begin
            @(vif.mon_cb);
            if (!vif.mon_cb.rst_n) begin
                if (it != null) begin
                    it.aborted = 1;
                    ap.write(it);
                    it = null;
                end
                idle = 0;
                continue;
            end

            if (vif.mon_cb.done) begin
                if (it == null) begin
                    `uvm_error("PROTOCOL", "done without a matching start")
                end else begin
                    for (int c = 0; c < 4; c++) it.result[c] = vif.mon_cb.result[c*16 +: 16];
                    ap.write(it);
                    it = null;
                end
                idle = 0;
            end

            if (vif.mon_cb.start) begin
                if (it != null) begin
                    it.saw_busy_start = 1;
                end else begin
                    it = accel_item::type_id::create("it");
                    for (int i = 0; i < 16; i++) it.weight[i] = vif.mon_cb.mem_weights[i*8 +: 8];
                    for (int r = 0; r < 4; r++)  it.x[r]      = vif.mon_cb.mem_inputs[r*8 +: 8];
                    it.gap = idle;
                end
            end else if (it == null) begin
                idle++;
            end
        end
    endtask
endclass

class accel_scoreboard extends uvm_subscriber #(accel_item);
    `uvm_component_utils(accel_scoreboard)
    int unsigned checked, aborted, overflowed;
    int unsigned column_errors[4];

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void write(accel_item t);
        bit overflow = 0;
        if (t.aborted) begin
            aborted++;
            return;
        end
        checked++;
        for (int c = 0; c < 4; c++) begin
            int unsigned full = t.full_sum(c);
            if (full > 16'hFFFF) overflow = 1;
            if (t.result[c] !== full[15:0]) begin
                column_errors[c]++;
                `uvm_error("MISMATCH", $sformatf("operation %0d column %0d: expected %0d, got %0d",
                                                 checked, c, full[15:0], t.result[c]))
            end
        end
        if (overflow) overflowed++;
    endfunction

    function void report_phase(uvm_phase phase);
        if (checked == 0) `uvm_error("EMPTY", "no operation was checked")
        `uvm_info("SCOREBOARD", $sformatf(
            "checked=%0d aborted_by_reset=%0d overflowed_16_bits=%0d errors_per_column=%0d/%0d/%0d/%0d",
            checked, aborted, overflowed,
            column_errors[0], column_errors[1], column_errors[2], column_errors[3]), UVM_NONE)
    endfunction
endclass

class accel_coverage extends uvm_subscriber #(accel_item);
    `uvm_component_utils(accel_coverage)

    // Data, sampled once per input lane or weight of a completed operation
    covergroup cg_data with function sample(int lane, bit [7:0] x, bit [7:0] w);
        cp_lane: coverpoint lane { bins lane[] = {[0:3]}; }
        cp_x:    coverpoint x { bins zero = {0}; bins one = {1}; bins mid = {[2:254]}; bins max = {255}; }
        cp_w:    coverpoint w { bins zero = {0}; bins one = {1}; bins mid = {[2:254]}; bins max = {255}; }
        x_by_lane: cross cp_lane, cp_x;
        x_by_w:    cross cp_x, cp_w;
    endgroup

    // Column results
    covergroup cg_result with function sample(int col, bit overflow);
        cp_col:      coverpoint col { bins col[] = {[0:3]}; }
        cp_overflow: coverpoint overflow { bins fits = {0}; bins wraps = {1}; }
        col_by_overflow: cross cp_col, cp_overflow;
    endgroup

    // Protocol, sampled once per operation
    covergroup cg_protocol with function sample(int gap, bit busy_start, bit aborted);
        // Two idle cycles is the minimum, because the driver reloads the memories in between
        cp_gap:        coverpoint gap { bins shortest = {[0:2]}; bins few = {[3:5]}; bins many = {[6:$]}; }
        cp_busy_start: coverpoint busy_start { bins no = {0}; bins yes = {1}; }
        cp_aborted:    coverpoint aborted { bins no = {0}; bins yes = {1}; }
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_data     = new();
        cg_result   = new();
        cg_protocol = new();
    endfunction

    function void write(accel_item t);
        cg_protocol.sample(t.gap, t.saw_busy_start, t.aborted);
        if (t.aborted) return;
        for (int i = 0; i < 16; i++) cg_data.sample(i / 4, t.x[i / 4], t.weight[i]);
        for (int c = 0; c < 4; c++)  cg_result.sample(c, t.full_sum(c) > 16'hFFFF);
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("COVERAGE", $sformatf("data=%0.1f%% result=%0.1f%% protocol=%0.1f%%",
            cg_data.get_inst_coverage(), cg_result.get_inst_coverage(),
            cg_protocol.get_inst_coverage()), UVM_NONE)
    endfunction
endclass

class accel_agent extends uvm_agent;
    `uvm_component_utils(accel_agent)
    uvm_sequencer #(accel_item) sequencer;
    accel_driver                driver;
    accel_monitor               monitor;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        monitor = accel_monitor::type_id::create("monitor", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = uvm_sequencer#(accel_item)::type_id::create("sequencer", this);
            driver    = accel_driver::type_id::create("driver", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass

class accel_env extends uvm_env;
    `uvm_component_utils(accel_env)
    accel_agent      agent;
    accel_scoreboard scoreboard;
    accel_coverage   coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = accel_agent::type_id::create("agent", this);
        scoreboard = accel_scoreboard::type_id::create("scoreboard", this);
        coverage   = accel_coverage::type_id::create("coverage", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        agent.monitor.ap.connect(scoreboard.analysis_export);
        agent.monitor.ap.connect(coverage.analysis_export);
    endfunction
endclass

// Each test overrides run_sequences(). Pick one with +UVM_TESTNAME=<name>.
class accel_base_test extends uvm_test;
    `uvm_component_utils(accel_base_test)
    accel_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = accel_env::type_id::create("env", this);
    endfunction

    virtual task run_sequences();
    endtask

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        run_sequences();
        #50ns;                               // let the monitor see the last cycle
        phase.drop_objection(this);
    endtask
endclass

class accel_corner_test extends accel_base_test;
    `uvm_component_utils(accel_corner_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    task run_sequences();
        accel_corner_seq seq = accel_corner_seq::type_id::create("seq");
        seq.start(env.agent.sequencer);
    endtask
endclass

class accel_random_test extends accel_base_test;
    `uvm_component_utils(accel_random_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    task run_sequences();
        accel_random_seq seq = accel_random_seq::type_id::create("seq");
        void'($value$plusargs("COUNT=%d", seq.count));
        seq.start(env.agent.sequencer);
    endtask
endclass

class accel_reset_test extends accel_base_test;
    `uvm_component_utils(accel_reset_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    task run_sequences();
        accel_reset_seq seq = accel_reset_seq::type_id::create("seq");
        seq.start(env.agent.sequencer);
    endtask
endclass

// Everything in one simulation, so one coverage report describes the whole plan.
class accel_full_test extends accel_base_test;
    `uvm_component_utils(accel_full_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    task run_sequences();
        accel_corner_seq corner = accel_corner_seq::type_id::create("corner");
        accel_reset_seq  rst    = accel_reset_seq::type_id::create("rst");
        accel_random_seq rnd    = accel_random_seq::type_id::create("rnd");
        void'($value$plusargs("COUNT=%d", rnd.count));
        corner.start(env.agent.sequencer);
        rst.start(env.agent.sequencer);
        rnd.start(env.agent.sequencer);
    endtask
endclass

endpackage

`timescale 1ns/1ps
// Protocol assertions, bound into the design so the RTL files stay untouched.
module accel_sva #(parameter int SIZE = 4) (
    input logic        clk, rst_n, start, done, en, load_weight,
    input logic [1:0]  state,
    input logic [63:0] result
);
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    localparam logic [1:0] IDLE = 2'b00;
    default clocking @(posedge clk); endclocking

    // SIZE load cycles, 2*SIZE-1 compute cycles, plus one each to accept, finish and sample.
    localparam int LATENCY = 3*SIZE + 1;
    a_start_to_done: assert property (disable iff (!rst_n)
        state == IDLE && start |-> ##LATENCY done)
        else `uvm_error("SVA", "done did not arrive exactly LATENCY cycles after start")

    a_done_one_cycle: assert property (disable iff (!rst_n) done |=> !done)
        else `uvm_error("SVA", "done lasted more than one cycle")

    a_load_needs_enable: assert property (disable iff (!rst_n) load_weight |-> en)
        else `uvm_error("SVA", "load_weight high while the array is disabled")

    a_result_holds: assert property (disable iff (!rst_n) !en |=> $stable(result))
        else `uvm_error("SVA", "result changed while the array was disabled")

    a_reset_clears: assert property (!rst_n |-> !done && !en && result == 0)
        else `uvm_error("SVA", "outputs not cleared by reset")

    c_start_while_busy: cover property (disable iff (!rst_n) state != IDLE && start);
endmodule

bind top accel_sva #(.SIZE(SIZE)) sva (
    .clk(clk), .rst_n(rst_n), .start(start), .done(done), .en(en),
    .load_weight(load_weight), .state(brain.current_state), .result(result)
);

`timescale 1ns/1ps
module tb_top;
    import uvm_pkg::*;
    import accel_pkg::*;

    logic clk = 0;
    always #5 clk = ~clk;

    accel_if vif (.clk(clk));

    top dut (
        .clk(clk), .rst_n(vif.rst_n), .start(vif.start),
        .done(vif.done), .result(vif.result)
    );

    // Memory back door (the controller only ever reads address 0)
    always @(posedge clk) if (vif.bd_load) begin
        dut.weight_buffer.ram[0] <= vif.bd_weights;
        dut.input_buffer.ram[0]  <= vif.bd_inputs;
    end
    assign vif.mem_weights = dut.weight_buffer.ram[0];
    assign vif.mem_inputs  = dut.input_buffer.ram[0];

    initial begin
        uvm_config_db#(virtual accel_if)::set(null, "*", "vif", vif);
        run_test();
    end
endmodule
