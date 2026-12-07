// Self-checking testbench for __TOP__. Must end by printing exactly one of
// "TB PASS: ..." or "TB FAIL: ...": the flow decides on that line.
// TODO: replace the placeholder checks with ones written from the spec.
`timescale 1ns/1ps
module tb___TOP__;
    localparam PERIOD = 20;
    reg clk = 1'b0, rst_n = 1'b0;
    reg  [7:0] d = 8'd0;
    wire [7:0] q;
    __TOP__ dut (.clk(clk), .rst_n(rst_n), .d_i(d), .q_o(q));
    always #(PERIOD / 2) clk = ~clk;
`ifdef SDF_FILE
    initial $sdf_annotate(`SDF_FILE, dut, , "sdf_annotate.log", "MAXIMUM");
`endif
    reg [15:0] vec [0:4095];
    integer n, errors, k;
    initial begin
`ifdef DUMP_VCD
        $dumpfile(`DUMP_VCD);
        $dumpvars(1, dut);   // the DUT's own signals (not the vector memory)
`endif
        for (k = 0; k < 4096; k = k + 1) vec[k] = 16'bx;
        $readmemh("vectors.mem", vec);
        n = 0; errors = 0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        while (n < 4096 && ^vec[n] !== 1'bx) begin
            d = vec[n][15:8];
            @(negedge clk);
            if (q !== vec[n][7:0]) begin
                $display("MISMATCH vector %0d: q=%h expected %h", n, q, vec[n][7:0]);
                errors = errors + 1;
            end
            n = n + 1;
        end
        $display("TB FAIL: placeholder testbench - write the real one (%0d vectors, %0d errors)", n, errors);
        $finish;
    end
endmodule
