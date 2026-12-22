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
