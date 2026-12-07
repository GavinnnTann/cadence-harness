# The PDK profile: site/pdk.sh

Every process-specific value the flow uses lives in `site/pdk.sh`. That file
is bash, sourced on the server before each stage, and git-ignored. The
scripts in `flow/` contain no kit names, paths or layer names.
`site/pdk.sh.example` lists every variable, and `site/examples/ams_c35b3/`
is a complete, tested profile.

**Tested kits:** ams C35B3C0 (0.35 µm, 3 metals, hitkit 4.10). Every stage
of the example design passes on it. Other kits should need only a profile
(and perhaps a `site/hooks/oa_init.sh`). If one needs more, it's a gap in
`flow/`: please open an issue.

## Finding the values

`bin/c2v discover [pdk-root...]` surveys the server (read-only) and writes
`site/discovery.txt`: the tools on PATH, environment variables that look like
install roots, and candidate files for each variable below. With no
arguments it looks under `$*_DIR`/`$*_HOME`/`$*_ROOT` variables that mention
a PDK, and under the usual install folders.

## Variables, by stage

### Genus, Innovus, Xcelium

| Variable | Example | Notes |
|---|---|---|
| `PDK_LIB_SYN` | `.../CORELIB_TYP.lib` | typical corner for synthesis (defaults to `PDK_LIB_SLOW`) |
| `PDK_LIB_SLOW` | `.../CORELIB_WC.lib` | **required**; setup analysis and timing models |
| `PDK_LIB_FAST` | `.../CORELIB_BC.lib` | hold analysis |
| `PDK_LEF` | `tech.lef cells.lef` | **required**; the technology LEF first |
| `PDK_QRC_TECH` / `PDK_CAP_TABLE` | `.../qrcTechFile` | Innovus RC extraction; QRC preferred |
| `PDK_VERILOG` | `cells.v udp.v` | cell models for the gate-level simulations |
| `PDK_DONT_USE` | `*X0 DLY*` | cells to avoid |
| `PDK_SITE` | `core` | **required**; the core `SITE` in the cell LEF |
| `PDK_ROUTING_LAYERS` | `M1 M2 M3` | **required**; bottom to top, the layers routing may use |
| `PDK_POWER_NET`, `PDK_GROUND_NET` | `VDD`, `VSS` | the block's supply nets and pins |
| `PDK_CELL_POWER_PINS`, `PDK_CELL_GROUND_PINS` | `vdd!`, `gnd!` | supply pin names inside the cells (`PIN … USE POWER` in the LEF) |
| `PDK_CORE_MARGIN` | 14 | µm between die and core: must hold the ring |
| `PDK_RING_LAYERS` | `M1 M2` | horizontal, then vertical ring layer |
| `PDK_RING_WIDTH`, `_SPACING`, `_OFFSET` | 3, 0.6, 0.6 | µm |
| `PDK_STRIPE_PITCH`, `PDK_STRIPE_LAYER`, `PDK_STRIPE_WIDTH` | 100, M2 | vertical power stripes for wide blocks; 0 = ring only |
| `PDK_PIN_LAYER_LR`, `PDK_PIN_LAYER_TB` | `M3`, `M2` | pin layers on the side and top/bottom edges (each must route across the edge) |
| `PDK_ENDCAP` | `ENDCAP` | end-cap cell, if the kit has them |
| `PDK_CTS_BUFFERS`, `PDK_CTS_INVERTERS` | `CLKBU2 CLKBU4` | clock-tree cells |
| `PDK_CTS_LAYERS` | `M2 M3` | bottom and top preferred clock layers. A short metal stack needs this: the default route types ask for layers it doesn't have |
| `PDK_SIGNAL_BOTTOM_LAYER` | `M2` | prefer signal routing above M1 (optional) |
| `PDK_FILLERS` | `FILL25 FILL10 FILL2 FILL1` | filler cells, largest first |
| `PDK_LVS_PHYS_CELLS` | `FILL25 FILL10 FILL2` | physical-only cells **that contain devices**; they must be in the LVS netlist |
| `PDK_LEF_VERSION` | 5.8 | for the block's abstract |

### Virtuoso (oa)

| Variable | Example | Notes |
|---|---|---|
| `PDK_CDS_LIB` | `$KIT/cds.lib` | a kit cds.lib to include (`SOFTINCLUDE`) |
| `PDK_OA_LIBS` | `TECH=/p/TECH CORE=/p/CORE` | extra `DEFINE`s for cds.lib |
| `PDK_TECH_LIB` | `TECH_C35B3` | technology library for `def2oa -techRefs` |
| `PDK_CELL_LIB` | `CORELIB` | standard-cell OA library with abstract, layout, symbol and transistor schematic views |
| `PDK_LAYERMAP` | `.../TECH.layermap` | `strmout` layer map |
| `PDK_PIN_LABELS` | `MET1:PIN:metal1 MET2:PIN:metal2` | for each metal, the layer and purpose its pin text goes on. The LVS deck reads port names from these |
| `PDK_SUPPLY_PIN_LAYER` | `MET2` | supply pins are made on the widest ring shape on this layer |
| `PDK_PIN_LABEL_HEIGHT` | 0.6 | µm |
| `PDK_IHDL_POWER`, `PDK_IHDL_GROUND` | `vdd!`, `gnd!` | net names `ihdl` gives the supplies (default: the cell supply pins) |

If the kit needs start-up files in the Virtuoso workspace (a `.cdsinit`,
tech bindings, its own env files), put the commands that make them in
`site/hooks/oa_init.sh`. It runs in the workspace after `cds.lib` is written.

### PVS, Quantus (lvs, drc, pex)

| Variable | Example | Notes |
|---|---|---|
| `PDK_CDL_VIEWS` | `auCdl cmos_sch schematic` | views `si` descends through, down to transistors |
| `PDK_LVS_RENAME` | `vdd!=VDD gnd!=VSS` | CDL net renames: the cells' global supplies become the block's pins |
| `PDK_LVS_DECK`, `PDK_DRC_DECK` | `.../lvs.pvl` | the kit's PVS rules, included after c2v's report settings |
| `PDK_LVS_PRE`, `PDK_DRC_PRE` | `site/lvs_pre.pvl` | optional PVS lines placed **before** the deck include (custom property checks, filters) |
| `PDK_LVS_CDL_EXTRA` | `site/extra.cdl` | optional CDL appended to the source netlist |
| `PDK_PVS_LVS_OPTS`, `PDK_PVS_DRC_OPTS` | | extra `pvs` options |
| `PDK_DRC_WAIVE` | `^INFO_ _DIE_RATIO_` | regexes of rules that cannot pass on a lone block (density, die-level fill) or are information only. **Write why** in a comment |
| `PDK_QRC_DIR` | `.../QRC-typical` | Quantus technology folder |
| `PDK_QRC_MERGE_OPTS` | `-extract_mos_diffusion_res_by_device` | options the kit's RCX files repeat that this Quantus wants once (comma-merged in a local copy) |

### Spectre

| Variable | Example | Notes |
|---|---|---|
| `PDK_SPECTRE_INCLUDES` | `/m/process.scs\|/m/opt.scs\|/m/mos.scs section=tm` | model includes, **in the kit's order**, separated by `\|` |
| `PDK_SUPPLY_VOLTAGE` | 3.3 | V |
| `PDK_SPECTRE_MODEL_MAP` | `nmos4=modn pmos4=modp` | device names in the LVS and extraction netlists → the kit's Spectre models |
| `PDK_SPECTRE_DROP_MODELS` | `p_nwd` | devices to leave out (e.g. reverse-biased well diodes) |

## Porting checklist

1. `bin/c2v doctor`: every path exists.
2. `bin/c2v run gcd front`: libraries, RTL reading, cell models.
3. `bin/c2v run gcd pnr sim_pnr snap`: LEF, site, layers, ring, pins, CTS, fillers. Look at `img/pnr_layout.png`.
4. `bin/c2v run gcd oa lvs`: OA libraries, layer map, pin labels, CDL views, supply renames.
5. `bin/c2v run gcd drc`: decide the block-level waivers, and write down why.
6. `bin/c2v run gcd pex spectre`: QRC, model includes, model map.
