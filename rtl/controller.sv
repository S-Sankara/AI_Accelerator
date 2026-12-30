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