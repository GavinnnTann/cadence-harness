// gcd: greatest common divisor of two unsigned W-bit numbers, by repeated
// subtraction. Load with a one-cycle `start`; `done_o` pulses when
// `result_o` holds gcd(a_i, b_i). gcd(0, 0) = 0.
module gcd #(
    parameter W = 8
) (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start,
    input  wire [W-1:0] a_i,
    input  wire [W-1:0] b_i,
    output reg  [W-1:0] result_o,
    output reg          done_o,
    output wire         busy_o
);
    reg [W-1:0] a, b;
    reg         running;

    assign busy_o = running;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a        <= {W{1'b0}};
            b        <= {W{1'b0}};
            running  <= 1'b0;
            result_o <= {W{1'b0}};
            done_o   <= 1'b0;
        end else begin
            done_o <= 1'b0;
            if (start && !running) begin
                a       <= a_i;
                b       <= b_i;
                running <= 1'b1;
            end else if (running) begin
                if (b == {W{1'b0}}) begin
                    result_o <= a;
                    done_o   <= 1'b1;
                    running  <= 1'b0;
                end else if (a < b) begin
                    a <= b;
                    b <= a;
                end else begin
                    a <= a - b;
                end
            end
        end
    end
endmodule
