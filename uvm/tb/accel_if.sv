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
