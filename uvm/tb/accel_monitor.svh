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
