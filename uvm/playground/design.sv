`timescale 1ns/1ps

module processing_element #(
    parameter WIDTH = 8
)(
    input  logic clk,
    input  logic rst_n,
    input  logic en,
    input  logic load_weight,
    input  logic [WIDTH-1:0] weight_in,
    input  logic [WIDTH-1:0] xin,
    input  logic [(2*WIDTH)-1:0] pin,
    output logic [WIDTH-1:0] xout,
    output logic [(2*WIDTH)-1:0] pout
);
    logic [WIDTH-1:0] weight_reg;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_reg <= 0;
            xout <= 0;
            pout <= 0;
        end else if (en) begin
            if (load_weight) begin
                weight_reg <= weight_in;
            end else begin
                xout <= xin;
                pout <= (xin * weight_reg) + pin;
            end
        end
    end
endmodule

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

// rtl/controller.sv
module controller #(
    parameter ARRAY_SIZE = 4
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,          // Signal from user to begin
    
    // Control signals to the Systolic Array
    output logic en,
    output logic load_weight,
    output logic done,
    
    // Address signals to Memory
    output logic [3:0] weight_addr,
    output logic [3:0] input_addr
);

    // State Definitions
    typedef enum logic [1:0] {
        IDLE    = 2'b00,
        LOAD    = 2'b01,
        COMPUTE = 2'b10,
        FINISH  = 2'b11
    } state_t;

    state_t current_state, next_state;
    logic [7:0] counter;

    // 1. State Register //sequential block to update the current state on clock edge
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) current_state <= IDLE;
        else        current_state <= next_state;
    end

    // 2. Next State Logic. //combinational block to determine the next state based on current state and inputs
    always_comb begin
        next_state = current_state;
        case (current_state)
            IDLE:    if (start) next_state = LOAD;
            LOAD:    if (counter == ARRAY_SIZE - 1) next_state = COMPUTE;
            // The last column needs 2N-1 enabled cycles: N-1 for x to cross the row, N for the sum to come down
            COMPUTE: if (counter == (ARRAY_SIZE * 3 - 2)) next_state = FINISH;
            FINISH:  next_state = IDLE;
        endcase
    end

    // 3. Output/Counter Logic
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0;
            en <= 0;
            load_weight <= 0;
            done <= 0;
            weight_addr <= 0;
            input_addr <= 0;
        end else begin
            case (current_state)
                IDLE: begin
                    counter <= 0;
                    done <= 0;
                    en <= 0;
                    load_weight <= 0;
                    weight_addr <= 0; // initialize weight address to 0 for the first cycle of loading
                    input_addr <= 0; // initialize input address to 0 for the first cycle of computation
                end
                LOAD: begin
                    en <= 1;
                    load_weight <= 1;
                    counter <= counter + 1;
                    weight_addr <= counter;
                    weight_addr <= 0; // always read from this address 0 for this test
                end
                COMPUTE: begin
                    load_weight <= 0;
                    en <= 1;
                    counter <= counter + 1;
                    input_addr <= 0; // always read from this address 0 for this test
                end
                FINISH: begin
                    done <= 1;
                    en <= 0;
                end
            endcase
        end
    end

endmodule

// rtl/sram.sv
module sram #(
    parameter ADDR_WIDTH = 4, 
    parameter DATA_WIDTH = 32 // 4 inputs * 8 bits
)(
    input  logic clk,
    input  logic [ADDR_WIDTH-1:0] addr,
    input  logic en,
    output logic [DATA_WIDTH-1:0] data_out
);

    // Memory array (256 rows of 32 bits)
    logic [DATA_WIDTH-1:0] ram [0:(2**ADDR_WIDTH)-1];

    // Read logic: Data is available 1 cycle after address is set
    //always_ff @(posedge clk) begin
    //    if (en) begin
    //        data_out <= ram[addr];
    //    end
    //end
    // Asynchronous Read: Data appears immediately when addr changes
    assign data_out = ram[addr];

    // Note: In a real project, we would load this RAM from a file (.hex)
endmodule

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
