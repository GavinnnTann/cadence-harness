---
name: c2v-design
description: Turn a natural-language hardware request into a design folder - a written spec, synthesizable Verilog RTL, a Python golden model that writes test vectors, a self-checking SystemVerilog testbench and SDC constraints - and get it to TB PASS in Xcelium. Use when the user asks for a new block ("make me a UART/FIR/counter/..."), or to change an existing design's behaviour.
---

# c2v-design

Goal: `designs/<d>/` holds a spec, RTL and a testbench that can fail, and
`bin/c2v run <d> sim_rtl` reports `PASS TB PASS: <n> vectors`.

## 1. Pin down the spec before writing RTL

Write `designs/<d>/README.md` (the template has the layout):

- ports: name, direction, width, meaning; one clock, active-low async reset `rst_n` unless told otherwise;
- clock period (default 20 ns, 50 MHz) and reset behaviour;
- behaviour cycle by cycle: latency, handshakes, what happens on illegal input;
- corner cases the tests must cover.

If the request leaves a choice that changes the interface or the timing,
ask. Otherwise pick a sensible default and write it down in the spec.

## 2. Scaffold

`bin/c2v new <d>` (letters, digits and `_`). It creates `design.sh`, `README.md`,
`rtl/<d>.v`, `tb/tb_<d>.sv`, `tb/gen_vectors.py` and `constraints/<d>.sdc`, all
placeholders. The template testbench prints TB FAIL on purpose.

## 3. RTL (`rtl/`)

- Synthesizable Verilog-2001 or SystemVerilog. No `initial`, no delays, no
  `$display` in RTL. Registers on `posedge clk or negedge rst_n`.
- Keep the top module name equal to the design name (`DESIGN_TOP`).
- List every file, in order, in `DESIGN_RTL` in `design.sh`.

## 4. Golden model and testbench (`tb/`)

Follow `designs/gcd/` as the reference:

- `tb/gen_vectors.py`: an independent model of the spec, in **standard-library
  Python 3.6** (it runs on the server). It writes `vectors.mem` into the
  current folder: edge cases first, then seeded random cases.
- `tb/tb_<d>.sv`: reads `vectors.mem`, drives inputs and **checks outputs on
  the falling clock edge** (half a period of margin, which also holds on the
  gate netlists with SDF), counts errors, and ends with exactly one of
  `TB PASS: <n> vectors` or `TB FAIL: ...`. Keep the `SDF_FILE` and
  `DUMP_VCD` ifdef blocks from the template: the flow defines them.
- Name the instance `dut`. The SDF is annotated onto it.
- Wait on handshakes with a timeout, and count a timeout as an error.

## 5. Constraints (`constraints/<d>.sdc`)

`create_clock` on the clock port, input and output delays (a fifth of the
period is a fair default), `set_false_path -from` the reset, and a load on
the outputs. List ports explicitly, as the gcd example does.

## 6. Run until it passes, then prove the testbench can fail

1. `bin/c2v run <d> sim_rtl`, then `bin/c2v wait <d>`.
2. On FAIL: `bin/c2v log <d> sim_rtl 80 'MISMATCH|TIMEOUT|\*E,|TB '`. Decide
   whether the RTL or the model is wrong by going back to the spec, never
   by making the two agree blindly.
3. Mutation test, once: corrupt one expected value (or one RTL operator),
   run sim_rtl, see `TB FAIL`, then restore it. Tell the user you did.
4. Optional, if installed locally: `verilator --lint-only -Wall rtl/*.v`
   catches width mismatches before the server sees them.

Then continue with `c2v-implement`.
