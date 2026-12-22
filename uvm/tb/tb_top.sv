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
