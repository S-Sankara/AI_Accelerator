// rtl/top.sv
module top #(
    parameter DW = 8,
    parameter SIZE = 4
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,
    output logic done,
    output logic [(DW*2*SIZE)-1:0] result
);

    // Internal Wires - NOW 4 BITS TO MATCH MODULES
    logic en, load_weight;
    logic [3:0] w_addr; // Changed from 7:0 to 3:0
    logic [3:0] i_addr; // Changed from 7:0 to 3:0
    logic [(DW*SIZE*SIZE)-1:0] w_flat;
    logic [(DW*SIZE)-1:0] x_flat;

    // 1. Controller - Pass 4 as the ADDR_WIDTH
    controller #(SIZE) brain (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .en(en),
        .load_weight(load_weight),
        .done(done),
        .weight_addr(w_addr),
        .input_addr(i_addr)
    );

    // 2. Weight Memory - Set ADDR_WIDTH to 4
    sram #(4, DW*SIZE*SIZE) weight_buffer (
        .clk(clk),
        .addr(w_addr),
        .en(en),
        .data_out(w_flat)
    );

    // 3. Input Memory - Set ADDR_WIDTH to 4
    sram #(4, DW*SIZE) input_buffer (
        .clk(clk),
        .addr(i_addr),
        .en(en),
        .data_out(x_flat)
    );

    // 4. Systolic Array
    systolic_array #(DW, SIZE) muscle (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .load_weight(load_weight),
        .xin_flat(x_flat),
        .weight_flat(w_flat),
        .pout_flat(result)
    );

endmodule