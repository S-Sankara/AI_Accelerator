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
