# The flow

Every stage is a bash script in `flow/stages/`. It runs on the server in
`designs/<d>/build/work/<stage>/` and ends with a verdict in
`build/status/<stage>`. `bin/c2v run <d> <stages>` pushes the sources and
starts the stages, detached, as one job that stops at the first stage that
doesn't pass.

```
 your machine                          server: ~/$C2V_REMOTE
 ─────────────                         ─────────────────────
 designs/<d>/  (rtl, tb, sdc,  ─push─►  designs/<d>/          flow/run.sh <d> <stages>
   design.sh, spectre/)                   build/work/<stage>/  each tool runs here
 site/ (site.env, pdk.sh)      ─push─►  site/                   build/log/<stage>.log
 flow/                         ─push─►  flow/                   build/rpt/<stage>_*
                                                                build/out/  netlists, SDF, DEF, LEF, .lib, GDS, DSPF
 designs/<d>/build/            ◄─pull─  build/{status,rpt,log,img}  (+ out, wave)
```

## Stages

| Stage | Tool | In | Out | PASS when |
|---|---|---|---|---|
| `sim_rtl` | Xcelium | RTL, testbench, `DESIGN_TB_PREP` vectors | `wave/rtl.vcd` | `TB PASS`, no `*E` |
| `syn` | Genus | RTL, SDC, `PDK_LIB_SYN` | `out/<d>_syn.{v,sdc,sdf}`, `rpt/syn_*` | reports written, nothing unresolved (slack < 0 is WARN) |
| `sim_syn` | Xcelium | gate netlist + cell models + SDF | `wave/syn.vcd` | `TB PASS`, SDF annotated without errors |
| `pnr` | Innovus | gate netlist, LEF, slow/fast libs, QRC | `out/<d>.{def,lef}`, `out/<d>_pnr{,_pg,_lvs}.v`, `out/<d>_pnr.sdf`, `out/<d>_{wc,bc}.lib`, `rpt/pnr_*` | setup and hold WNS ≥ 0; DRC, connectivity and antenna clean |
| `sim_pnr` | Xcelium | routed netlist + SDF (slow corner) | `wave/pnr.vcd` | `TB PASS`, SDF annotated |
| `snap` | Innovus GUI under `xvfb-run` | the routed database | `img/pnr_{layout,placement,clock}.png` | pictures written |
| `oa` | Virtuoso: `def2oa`, SKILL, `strmout`, `ihdl` | DEF, LVS netlist | `out/<d>.gds(.gz)`, OA library, `img/oa_layout*.png` | GDS and schematic made |
| `lvs` | `si` (auCdl) + PVS | GDS, schematic | `rpt/lvs_compare.rpt` | `Run Result : MATCH` |
| `drc` | PVS | GDS | `rpt/drc_summary.rpt` | no results outside the waivers |
| `pex` | Quantus | the LVS database | `out/<d>.dspf` | parasitics extracted |
| `spectre` | Spectre | LVS CDL (or the DSPF), stimulus | `rpt/spectre_results.json` | `SPECTRE PASS` |

Groups: `front` = sim_rtl syn sim_syn; `impl` = syn sim_syn pnr sim_pnr;
`signoff` = oa lvs drc pex; `all` = every stage from sim_rtl to pex, snap included.
`spectre` runs on its own, because it needs a stimulus (`DESIGN_SPECTRE_STIM`).

When a stage reruns, the status of every later stage gets a `STALE` prefix,
so old results can't pass for new ones.

## A design folder

```
designs/<d>/
  design.sh            settings (below)
  README.md            the spec
  rtl/                 Verilog / SystemVerilog
  tb/tb_<d>.sv         self-checking testbench: prints TB PASS or TB FAIL
  tb/gen_vectors.py    golden model -> vectors.mem (Python 3.6, stdlib)
  constraints/<d>.sdc
  spectre/stimulus.py  optional: cycle table for the spectre stage
  build/               everything the tools write (git-ignored)
```

### design.sh

| Variable | Default | Meaning |
|---|---|---|
| `DESIGN_TOP` | folder name | top module |
| `DESIGN_TB` | `tb_<top>` | testbench module |
| `DESIGN_RTL` | required | RTL files in order, relative to the design folder (globs ok) |
| `DESIGN_TB_FILES` | required | testbench files |
| `DESIGN_SDC` | required | constraints |
| `DESIGN_INCDIRS` | | include folders for `` `include `` |
| `DESIGN_TB_PREP` | | command run in the sim folder before each simulation (writes `vectors.mem`) |
| `DESIGN_CLOCK_PORT` | | clock port(s): the clock tree, pins on top |
| `DESIGN_UTIL` | 0.6 | core utilisation |
| `DESIGN_ASPECT` | 1.0 | core height / width |
| `DESIGN_CORE_MARGIN` | `PDK_CORE_MARGIN` | µm between die and core (holds the ring) |
| `DESIGN_PINS` | | Innovus io file. Default: inputs left, outputs right, clock and reset on top |
| `DESIGN_PIN_SPACING` | 2 | tracks between pins |
| `DESIGN_SYN_EFFORT` | medium | Genus effort |
| `DESIGN_XRUN_OPTS` | | extra xrun options |
| `DESIGN_OA_LIB` | `<TOP>_LIB` | Virtuoso library name |
| `DESIGN_DRC_WAIVE` | | extra DRC rule regexes to waive (comment why) |
| `DESIGN_SPECTRE_STIM` | | command that writes `stimulus.json` (see `flow/py/c2v_spectre.py`) |

Any of these, and the `C2V_*` settings below, can be overridden for one run:
`bin/c2v run <d> pnr DESIGN_UTIL=0.5`.

### Run-time settings

| Variable | Where | Meaning |
|---|---|---|
| `C2V_CPUS` | site.env | CPUs for Innovus, Quantus and Spectre |
| `C2V_STAGE_TIMEOUT` | site.env | seconds before a stage is killed (default 14400) |
| `C2V_PVS_HOME` | site.env | PVS install, if `pvs` on PATH is something else |
| `C2V_SPECTRE_VIEW` | run override | `schematic` (default) or `pex` |
| `C2V_DRC_GDS` | run override | DRC another GDS, e.g. one with dummy fill |
| `C2V_SNAP_PX` | run override | picture size for snap |

`site/env.sh`, if it exists, is sourced before every stage (for
`module load` and the like).

## The testbench contract

- It prints exactly one final line, `TB PASS: ...` or `TB FAIL: ...`.
- It names the DUT instance `dut`, keeps the `SDF_FILE` and `DUMP_VCD` ifdef
  blocks from the template, and drives and checks on the falling clock edge.
  Then the same file works on the RTL and on both gate netlists.
- It reads its vectors from `vectors.mem` in the current folder, written by
  `DESIGN_TB_PREP`.
- It has been seen to fail once (a mutation test).

## Spectre stimulus

`DESIGN_SPECTRE_STIM` writes `stimulus.json`, a cycle table:

```json
{"period_ns": 20, "clock": "clk", "widths": {"a_i": 8},
 "cycles": [{"in": {"rst_n": 0}, "expect": {"done_o": 0}}, ...]}
```

In cycle k, inputs change at k·T, the clock rises at k·T + T/2, and `expect`
is sampled just before (k+1)·T. The netlist simulated is the CDL that LVS
matched against the layout (default), or Quantus's DSPF
(`C2V_SPECTRE_VIEW=pex`). Device names are mapped to the kit's Spectre
models by `PDK_SPECTRE_MODEL_MAP`. `designs/gcd/spectre/stimulus.py` shows
the pattern: a cycle-accurate Python model of the RTL writes the table.

## What the flow does not do (yet)

- **Chip-level integration** (pad ring, I/O cells, dummy fill, chip DRC).
  It is PDK-specific; the reference project this grew from did it by hand.
  `docs/traps.md` lists what it took, for an agent to adapt.
- **Multi-corner sign-off** beyond the slow (setup) and fast (hold) libraries.
- **Calibre or Pegasus decks.** The lvs and drc stages call PVS. Supporting
  another checker means one new stage script.
- **Equivalence checking** (Conformal). The gate and layout simulations
  re-run the full testbench instead.
