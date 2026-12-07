# Traps

Each of these cost a debugging round. Most looked like a design bug and
weren't. The flow already handles the ones marked **handled**. The rest are
for anyone extending it, human or agent.

## Server and transport

- **Login banners break `scp`/`sftp`.** Many EDA logins print a kit banner
  from `.cshrc`. **Handled:** c2v moves files as tar streams and reads only
  what comes after a marker line.
- **csh login shells.** Inline bash one-liners get parsed by csh.
  **Handled:** every remote step is piped to `bash -s`.
- **Spaces in paths** break Genus and Innovus, even with relative paths.
  **Handled:** `C2V_REMOTE` must be space-free. Your local path may contain
  spaces; c2v quotes it.
- **CRLF line endings** make Linux scripts fail silently (a CRLF shebang).
  **Handled:** `.gitattributes` forces LF and `c2v push` refuses CRLF.
- **Git Bash turns `$'\r'` into an empty string**, so `grep $'\r'` matches
  every file. Use `grep -P '\r'`.
- **Stale outputs pulled home and pushed back** once overwrote a fresh GDS,
  giving thousands of false DRC errors. **Handled:** outputs live only in
  `build/`, which is never pushed.
- **Old servers can't host VS Code Remote-SSH** (glibc < 2.28). c2v doesn't
  need it.
- **`pvs` on PATH may be Pegasus's wrapper.** Set `C2V_PVS_HOME`. Its `bin/`
  also holds a `def2oa`, so c2v puts it on PATH only for the lvs and drc
  stages.

## Tcl (Genus, Innovus)

- **A proc named like a tool command replaces it.** `proc syn_map {}` that
  calls `syn_map` recurses forever: Genus loops in `syn_generic` and writes a
  multi-GB log. **Handled:** every flow proc is `c2v_`-prefixed, and stages
  time out (`C2V_STAGE_TIMEOUT`).
- **Short metal stacks:** CCOpt's default route types ask for preferred
  layers that don't exist and come out empty. **Handled:** `PDK_CTS_LAYERS`
  names a route type.
- Post-route SI optimisation needs `timing_analysis_type ocv`.
  **Handled.**
- Timing-model export needs the view active for both setup and hold.
  **Handled.**
- Stylus details: attributes are `get_db $obj .attr`; `.core_bbox` is nested
  (take `lindex 0`); use `route_eco -fix_drc`, not `route_design -fix_drc`;
  `cut_rows` doesn't exist in stylus.

## Virtuoso and LVS

- **`def2oa` places flipped cells by the bound view's bounding box.** Real
  cell layouts often reach past the row, so every flipped cell lands a row
  off (VDD–VSS shorts). **Handled:** `-refViews abstract`, then rebind to
  layout.
- **The CDS log echoes the script's source** on `\i` lines, including the
  `printf("[ERROR]...")` strings in it. **Handled:** only `\o` and `\e` lines
  are read.
- **One unbalanced parenthesis in SKILL** closes a `let` early, and every
  line after it fails with "unbound variable". **Handled:**
  `tests/test_skill.py`.
- **PVS reads port names from pin-layer text**, which `def2oa` doesn't
  create. **Handled:** `label_pins.il` (`PDK_PIN_LABELS`).
- **Filler cells can hold dummy transistors.** If their schematics have
  devices, the LVS netlist must include them (`PDK_LVS_PHYS_CELLS`). Antenna
  fillers leave unconnected diodes (floating-net ERC), and some fillers
  contain resistors: leave both out of `PDK_FILLERS`.
- **auCdl netlisting:** `si -batch -command netlist` (not `nl`).
- **`si`'s Spectre netlister can exit silently in batch** (status 255, no
  message). **Handled:** the spectre stage simulates the auCdl netlist LVS
  already verified, converted to Spectre SPICE.
- **Kit cell layouts are IP.** GDS files and Virtuoso pictures stay out of
  git (`build/` is ignored).

## DRC, extraction, simulation

- **A lone block always trips whole-die rules** (metal density, top-metal
  fill blocks). Waive them by name with a reason (`PDK_DRC_WAIVE`). They
  belong to the chip.
- **Some kits' DRC decks recognise fill only by exact shape.** Any other
  isolated shape reads as a floating net.
- **Quantus rejects options a kit's RCX files repeat.** **Handled:**
  `PDK_QRC_MERGE_OPTS` merges them in a local copy. The PDK itself is never
  touched.
- **Spectre reads an include without the `.scs` extension as SPICE.**
  **Handled.**
- **Spectre model include order matters** (process, then process option,
  then the device section). **Handled:** `PDK_SPECTRE_INCLUDES` keeps it.
- **LVS and extraction name transistors generically** (`nmos4`); the models
  are named differently. **Handled:** `PDK_SPECTRE_MODEL_MAP`.
- **Gate-level simulation with SDF warns about timing checks the cell models
  don't have** (`SDFNEP`/`SDFNET`). Some percentage of checks annotate; zero
  means the SDF didn't apply. `status/sim_*.json` records the percentages.
- **Xcelium dumps gate-level vector wires bit by bit** in VCDs.
  **Handled:** `tools/c2v_wave.py` puts them back together.

## Chip level (not automated yet)

Lessons from taking a block to a full chip with an I/O pad ring on a
0.35 µm kit, for whoever automates it:

- **`def2oa` misplaces pads and macros as well.** Compute every instance's
  transform from the DEF and the LEF origins, then place it with SKILL.
- **Pads' core pins are wide.** Strap them to the ring with short straps
  spaced apart, because a narrow gap in a wide metal can count as a slot
  with its own length rule.
- **Pad cells' own geometry produces DRC and ERC results at their edges**
  (slots, substrate areas, shorted twin supply pads). Check each against the
  kit's documentation before waiving it.
- **Chip LVS with pads** may need device-property rules for the pads' ESD
  diodes (area without perimeter), placed before the deck include, plus a
  filtered short device.
- **Dummy fill:** few kits ship a fill generator for every layer. A script
  must place fill that meets density and the deck's exact fill shapes, then
  a second pass fills what the first missed.
- **Macro timing in chip simulation:** the chip's SDF treats each macro as
  sealed. Annotate the macro's own SDF onto every instance, or the chip
  simulation has no timing inside the macros.
- **Long M1 runs through empty rows** leave room only for fillers without
  well taps, which breaks the tap-distance rule. Prefer signals on M2 and
  above (`PDK_SIGNAL_BOTTOM_LAYER`), but don't force it: a hard floor causes
  shorts at macro pins.
