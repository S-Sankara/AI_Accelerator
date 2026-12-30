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
