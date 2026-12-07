// Self-checking testbench for gcd. Reads vectors.mem ({a, b, gcd} per line,
// written by gen_vectors.py), drives each vector, waits for done_o and
// compares. Ends with "TB PASS: <n> vectors" or "TB FAIL: ...".
// The same file runs on the RTL and on the gate netlists: flow/stages/sim.sh
// defines SDF_FILE for those (and DUMP_VCD always).
`timescale 1ns/1ps
module tb_gcd;
    localparam W = 8;
    localparam PERIOD = 20;
    localparam MAXV = 4096;

    reg          clk = 1'b0, rst_n = 1'b0, start = 1'b0;
    reg  [W-1:0] a = '0, b = '0;
    wire [W-1:0] result;
    wire         done, busy;

    gcd dut (.clk(clk), .rst_n(rst_n), .start(start), .a_i(a), .b_i(b),
             .result_o(result), .done_o(done), .busy_o(busy));

    always #(PERIOD / 2) clk = ~clk;

`ifdef SDF_FILE
    initial $sdf_annotate(`SDF_FILE, dut, , "sdf_annotate.log", "MAXIMUM");
`endif

    reg [3*W-1:0] vec [0:MAXV-1];
    integer n, errors, cycles, k;

    // Inputs change on the falling edge, outputs are checked on it: half a
    // period of margin either way, also with real gate delays.
    initial begin
`ifdef DUMP_VCD
        $dumpfile(`DUMP_VCD);
        $dumpvars(1, dut);   // the DUT's own signals (not the vector memory)
`endif
        for (k = 0; k < MAXV; k = k + 1) vec[k] = {3*W{1'bx}};
        $readmemh("vectors.mem", vec);
        errors = 0;
        n = 0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        while (n < MAXV && ^vec[n] !== 1'bx) begin
            @(negedge clk);
            a = vec[n][3*W-1:2*W];
            b = vec[n][2*W-1:W];
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;
            cycles = 0;
            while (!done && cycles < 4 * (1 << W)) begin
                @(negedge clk);
                cycles = cycles + 1;
            end
            if (!done) begin
                $display("TIMEOUT gcd(%0d, %0d)", a, b);
                errors = errors + 1;
            end else if (result !== vec[n][W-1:0]) begin
                $display("MISMATCH gcd(%0d, %0d) = %0d, expected %0d", a, b, result, vec[n][W-1:0]);
                errors = errors + 1;
            end
            n = n + 1;
        end
        if (n == 0)           $display("TB FAIL: no vectors read (is vectors.mem there?)");
        else if (errors == 0) $display("TB PASS: %0d vectors", n);
        else                  $display("TB FAIL: %0d of %0d vectors wrong", errors, n);
        $finish;
    end
endmodule
