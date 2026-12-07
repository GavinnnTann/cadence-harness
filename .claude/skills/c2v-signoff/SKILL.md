---
name: c2v-signoff
description: Take a routed design to transistor level and check it - Virtuoso layout and GDS (oa), PVS LVS and DRC, Quantus parasitic extraction (pex), and Spectre simulation of the LVS netlist or the extracted one. Use after pnr passes, or when the user asks for GDS, LVS, DRC, parasitics or a transistor-level simulation.
---

# c2v-signoff

Goal: `oa lvs drc pex` PASS (`signoff`), and `spectre` PASS when the design
has a stimulus.

## Run

```bash
bin/c2v run <d> signoff               # oa lvs drc pex
bin/c2v run <d> spectre               # schematic (the LVS-matched netlist)
bin/c2v run <d> spectre C2V_SPECTRE_VIEW=pex   # post-layout, with every wire's R and C
bin/c2v wait <d>
```

## What each stage proves

- **oa**: Innovus's DEF in Virtuoso, every cell bound to its real transistor
  layout, pins labelled, a stand-alone GDS (`out/<d>.gds`), and a schematic
  of the netlist. Pictures: `img/oa_layout*.png`. These show kit cell
  layouts, so **never commit or publish them**.
- **lvs**: the GDS's extracted transistors equal the netlist's
  (`Run Result : MATCH`).
- **drc**: the GDS against the kit's rules. A block alone always trips
  whole-die rules (density, top-metal fill). Those are waived by
  `PDK_DRC_WAIVE` and listed as `waived` in `status/drc.json`. Anything
  else is a real error.
- **pex**: a DSPF with the parasitic R and C (`out/<d>.dspf`).
- **spectre**: the transistor netlist, driven cycle by cycle from
  `DESIGN_SPECTRE_STIM`, with every listed output checked after every edge.

## Spectre stimulus for a new design

Copy `designs/gcd/spectre/stimulus.py`. It holds a cycle-accurate Python model
of the RTL. Each cycle gives `in` (port values) and `expect` (outputs after
the rising edge). Keep it short (tens of cycles): transistor simulation is
slow. Add `DESIGN_SPECTRE_STIM='python3 "$C2V_DESIGN_DIR/spectre/stimulus.py"'`
to design.sh. Mutation-test it once: flip an expected value and see
`SPECTRE FAIL`.

## When it fails

| Stage | Look at | Usual cause |
|---|---|---|
| oa | `bin/c2v log <d> oa` | wrong `PDK_TECH_LIB`/`PDK_CELL_LIB`/`PDK_OA_LIBS`/`PDK_LAYERMAP`; the kit needs `site/hooks/oa_init.sh` |
| lvs | `rpt/lvs_compare.rpt` (WARNINGS AND ERRORS) | supply names (`PDK_LVS_RENAME`), fillers with devices missing from the netlist (`PDK_LVS_PHYS_CELLS`), pins without text (`PDK_PIN_LABELS`) |
| drc | `rpt/drc_summary.rpt` | real errors: routing too dense near pins, or fillers without well taps. Fix in pnr, never by waiving |
| pex | `bin/c2v log <d> pex` | `PDK_QRC_DIR`; options the kit repeats (`PDK_QRC_MERGE_OPTS`) |
| spectre | `bin/c2v log <d> spectre` | model includes or order (`PDK_SPECTRE_INCLUDES`), device names (`PDK_SPECTRE_MODEL_MAP`), bus naming |

**Waivers:** add a DRC waiver only for a rule that cannot apply to a lone
block. Write the reason in a comment next to `DESIGN_DRC_WAIVE`, and tell
the user. Never waive to make a real error go away.
