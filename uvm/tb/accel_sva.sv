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
