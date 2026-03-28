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
