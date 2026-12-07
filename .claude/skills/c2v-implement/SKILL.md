---
name: c2v-implement
description: Synthesize (Genus), place and route (Innovus) and re-simulate a design on its gate netlists with SDF (Xcelium), then close timing, area or routing problems. Use after sim_rtl passes, when the user asks for synthesis, layout, timing, area or power numbers, or when syn/pnr/sim_syn/sim_pnr fails.
---

# c2v-implement

Goal: `syn sim_syn pnr sim_pnr snap` all PASS, and you can quote slack, area,
power and the die size.

## Run

```bash
bin/c2v run <d> syn sim_syn pnr sim_pnr snap     # or: impl, then snap
bin/c2v wait <d>                                   # repeat while exit 124
bin/c2v pull <d>
```

## Read the results

- `status/syn.json`: cells, area (µm²) and synthesis slack. Negative slack
  here is only a WARN; pnr decides.
- `status/pnr.json`: setup and hold WNS, die size, power, Innovus DRC,
  connectivity and antenna.
- `status/sim_pnr.json`: the testbench on the routed netlist with
  slow-corner SDF, and how much of the SDF annotated
  (`sdf_tchecks_annotated_pct`). Some kits' cell models lack timing checks
  their SDF names (`SDFNEP`/`SDFNET` warnings): that's normal at around
  30–80 %. Zero means the SDF didn't apply.
- Pictures: `build/img/pnr_layout.png`, `pnr_placement.png`, `pnr_clock.png`.
  Look at them: pins where you expect, the ring closed, no empty halves.

## Fixing

| Symptom | First things to try |
|---|---|
| setup WNS < 0 | read `rpt/pnr_timing.rpt` for the worst path; pipeline or simplify that logic in the RTL; or relax the clock in the SDC if the spec allows (ask) |
| hold WNS < 0 | usually fixed by pnr's hold optimisation; if not, check `set_input_delay` values and the clock definition |
| Innovus DRC or connectivity | lower `DESIGN_UTIL` (e.g. 0.5), increase `DESIGN_CORE_MARGIN`; look at `rpt/pnr_drc.rpt` |
| too many pins for the edge | give a pins file (`DESIGN_PINS`, Innovus io format) or a wider `DESIGN_ASPECT` |
| sim_syn/sim_pnr fails but sim_rtl passes | X-propagation from an unreset register, or a race in the testbench (drive and check on the falling edge); check `$sdf_annotate` targets `dut` |
| syn: unresolved references | a missing file in `DESIGN_RTL`, or a module name typo |

Overrides for one run, without editing files:
`bin/c2v run <d> pnr sim_pnr DESIGN_UTIL=0.5`.

After any RTL change, rerun from `sim_rtl`. Later stages are marked STALE
until you do.

Then continue with `c2v-signoff`.
