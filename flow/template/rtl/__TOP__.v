// __TOP__: TODO - replace this placeholder with the design.
module __TOP__ (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] d_i,
    output reg  [7:0] q_o
);
    always @(posedge clk or negedge rst_n)
        if (!rst_n) q_o <= 8'd0;
        else        q_o <= d_i;
endmodule
