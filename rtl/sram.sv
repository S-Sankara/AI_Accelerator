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