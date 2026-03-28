module systolic_array #(
    parameter DATA_WIDTH = 8,
    parameter ARRAY_SIZE = 4
)(
    input  logic clk,
    input  logic rst_n,
    input  logic en,
    input  logic load_weight,
    input  logic [(DATA_WIDTH*ARRAY_SIZE)-1:0] xin_flat,
    input  logic [(DATA_WIDTH*ARRAY_SIZE*ARRAY_SIZE)-1:0] weight_flat,
    output logic [(DATA_WIDTH*2*ARRAY_SIZE)-1:0] pout_flat
);

    // Flattened internal wires
    logic [(DATA_WIDTH * ARRAY_SIZE * (ARRAY_SIZE + 1)) - 1:0] h_bus;
    logic [(DATA_WIDTH * 2 * (ARRAY_SIZE + 1) * ARRAY_SIZE) - 1:0] v_bus;

    genvar i, j;
    generate
        for (i = 0; i < ARRAY_SIZE; i = i + 1) begin : boundaries
            assign h_bus[(i * (ARRAY_SIZE+1) + 0) * DATA_WIDTH +: DATA_WIDTH] = xin_flat[i * DATA_WIDTH +: DATA_WIDTH];
            assign v_bus[(0 * ARRAY_SIZE + i) * (DATA_WIDTH*2) +: (DATA_WIDTH*2)] = 0;
            assign pout_flat[i * (DATA_WIDTH*2) +: (DATA_WIDTH*2)] = v_bus[(ARRAY_SIZE * ARRAY_SIZE + i) * (DATA_WIDTH*2) +: (DATA_WIDTH*2)];
        end

        for (i = 0; i < ARRAY_SIZE; i = i + 1) begin : rows
            for (j = 0; j < ARRAY_SIZE; j = j + 1) begin : cols
                processing_element #(DATA_WIDTH) pe_inst (
                    .clk(clk),
                    .rst_n(rst_n),
                    .en(en),
                    .load_weight(load_weight),
                    .weight_in(weight_flat[(i * ARRAY_SIZE + j) * DATA_WIDTH +: DATA_WIDTH]),
                    .xin(h_bus[(i * (ARRAY_SIZE+1) + j) * DATA_WIDTH +: DATA_WIDTH]),
                    .xout(h_bus[(i * (ARRAY_SIZE+1) + (j+1)) * DATA_WIDTH +: DATA_WIDTH]),
                    .pin(v_bus[(i * ARRAY_SIZE + j) * (DATA_WIDTH*2) +: (DATA_WIDTH*2)]),
                    .pout(v_bus[((i+1) * ARRAY_SIZE + j) * (DATA_WIDTH*2) +: (DATA_WIDTH*2)])
                );
            end
        end
    endgenerate
endmodule