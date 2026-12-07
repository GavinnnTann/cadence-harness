# gcd: the example design

An 8-bit greatest-common-divisor unit, by repeated subtraction (Euclid). It is
small enough to go from RTL to LVS-clean GDS in a few minutes, and it
exercises every part of the flow: a clock, a reset, an FSM, a datapath, and a
golden model in Python.

## Spec

| Port | Dir | What |
|---|---|---|
| `clk` | in | clock, 50 MHz target (20 ns) |
| `rst_n` | in | asynchronous reset, active low |
| `start` | in | pulse for one cycle to load `a_i` and `b_i` (ignored while busy) |
| `a_i`, `b_i` | in [7:0] | the operands |
| `result_o` | out [7:0] | gcd(a, b); gcd(0, 0) = 0 |
| `done_o` | out | high for exactly one cycle when `result_o` is new |
| `busy_o` | out | high while computing |

Worst case is gcd(255, 1): 255 subtractions.

## Verification

`tb/gen_vectors.py` (the golden model: Python's `math.gcd`) writes 200
vectors, edge cases first. `tb/tb_gcd.sv` drives each one, waits for
`done_o` and compares. It prints `TB PASS: <n> vectors` or `TB FAIL`.

## Run it

```bash
bin/c2v run gcd all        # sim_rtl syn sim_syn pnr sim_pnr oa lvs drc pex
bin/c2v wait gcd
bin/c2v pull gcd
```
