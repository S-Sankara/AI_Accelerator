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
