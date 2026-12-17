---
name: c2v-report
description: Show the user what a cadence-harness run produced - pull the results, look at the layout and waveform pictures, write designs/<d>/build/REPORT.md with every verdict and key number, and summarize it honestly. Use when a run finishes, when the user asks "how did it go", for numbers (area, timing, power), or for pictures of the layout.
---

# c2v-report

1. Run `bin/c2v pull <d>` (add `--wave` for VCDs, `--out` for netlists, GDS
   and LEF).
2. Run `python tools/c2v_report.py <d>`. It writes `designs/<d>/build/REPORT.md`,
   with a table of every stage (verdict, time, key numbers) and links to
   every picture.
3. **Look at the pictures yourself** before describing them. They are PNGs
   under `designs/<d>/build/img/`:
   - `pnr_layout.png`: the routed block (cell outlines, power ring, wires, pins);
   - `pnr_placement.png`: cells only, which shows the placement density;
   - `pnr_clock.png`: the clock net highlighted;
   - `oa_layout.png`, `oa_layout_zoom.png`: transistor-level layout from
     Virtuoso (kit IP: show it to the user locally, never publish it);
   - waveforms: `python tools/c2v_wave.py <d> [rtl|syn|pnr] --signals 'regex'`
     writes `img/wave_<kind>.png` from the pulled VCD (needs `pull --wave`).
4. A local preview of the GDS (needs the `klayout` pip package):
   `python tools/c2v_gds.py <d>` writes `img/gds_preview.png`.
5. Summarize for the user, in this order:
   - the verdict line for every stage that ran, with any FAIL or WARN first;
   - numbers: cells, area (µm²), die size, setup and hold slack at the clock
     the SDC sets, power (Innovus estimate, plus Spectre if it ran), LVS
     result, DRC result with what was waived and why;
   - what was **not** checked: other corners, chip-level integration (pads),
     and the fact that nothing here is silicon.
