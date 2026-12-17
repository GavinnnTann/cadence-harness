# cadence-harness

**Describe a digital block in plain language. Your AI agent carries it from
RTL to an LVS-clean, extracted layout on your Cadence server, from VS Code.**

cadence-harness is a repository you clone. It turns Claude Code or Codex into
a Cadence flow engineer. The agent writes the spec, the RTL, a Python golden
model and a self-checking testbench. Then it drives Xcelium, Genus, Innovus,
Virtuoso, PVS, Quantus and Spectre on a remote Linux server over SSH, and
reports verdicts it can prove.

```text
you:   "Make an 8-bit GCD unit and take it to layout."
agent: spec -> RTL -> golden model + testbench -> c2v run gcd all -> ...
  sim_rtl  PASS TB PASS: 200 vectors
  syn      PASS 94 cells, 14323 um2; slack +14.166 ns
  sim_syn  PASS TB PASS: 200 vectors
  pnr      PASS setup +9.304 ns; hold +0.295 ns; die 196.0 x 171.6 um; 0.69 mW
  sim_pnr  PASS TB PASS: 200 vectors
  snap     PASS 3 pictures in img/
  oa       PASS GDS 246 kB; 29 pins labelled
  lvs      PASS MATCH
  drc      PASS clean (14 waived results in 9 rules)
  pex      PASS 7589 R, 46709 C, 2.619 pF
  spectre  PASS SPECTRE PASS: 72 checks, 1.241 mW      (post-layout, every output after every edge)
```

That is the bundled example, `designs/gcd`, on the ams C35B3 0.35 µm kit.
Every line is a verdict the flow derives from the tools' own reports.

| Innovus: the routed block | Post-layout gate simulation (SDF) |
|---|---|
| ![gcd routed in Innovus](docs/img/gcd_pnr_layout.png) | ![gcd waveforms](docs/img/gcd_wave_pnr.png) |

## Why

The Cadence tools are scriptable, but the scripts are where the time goes.
Each tool has its own language (Tcl, SKILL, PVS rules). Every kit has its
own names, and every server has its own quirks (csh logins, banners that
break `scp`, Python 3.6). Agents are good at exactly this kind of work. What
they lack is a harness that makes each step reproducible and each result
checkable. This repo is that harness:

- **One command per step.** `bin/c2v run <design> <stages>` pushes the
  sources, runs the tools in batch on the server, detached, and leaves a
  verdict per stage.
- **Verdicts, not vibes.** A stage passes only on explicit evidence:
  `TB PASS`, positive slack, `Run Result : MATCH`, a DRC with nothing outside
  documented waivers, and Spectre checking every output after every clock
  edge. Agents are told to report only those.
- **Nothing new on the server.** No daemon, no Python packages, no admin
  rights, and no VS Code Server (which old EDA hosts can't run anyway). Just
  SSH and the tools you already have.
- **PDK-agnostic scripts.** Every process-specific value lives in one
  git-ignored profile, `site/pdk.sh`, which the agent can fill in by
  surveying your server.
- **Written for agents.** `AGENTS.md`, six skills (setup, design, implement,
  sign-off, debug, report), an MCP server, and a list of traps that each
  cost a real debugging round.

## Quick start

```bash
git clone https://github.com/GavinnnTann/cadence-harness && cd cadence-harness
code .                       # open in VS Code with Claude Code or Codex
```

Then ask your agent: **"Set up cadence-harness for my server."** It follows
[docs/setup.md](docs/setup.md), and you type your password exactly once,
to install an SSH key. Or do it by hand:

```bash
bin/c2v init                 # site/site.env + site/pdk.sh (yours, git-ignored)
#   edit site/site.env: C2V_HOST=<ssh alias>, C2V_REMOTE=<workspace folder>
bin/c2v discover             # survey the server's tools and PDKs -> site/discovery.txt
#   fill in site/pdk.sh (docs/pdk-profile.md), or let the agent do it
bin/c2v doctor               # checks everything
bin/c2v run gcd all && bin/c2v wait gcd
```

Then: **"Design a UART transmitter at 115200 baud from 50 MHz and take it to
layout."**

## How it works

```text
 VS Code + agent (your machine)                      Cadence server (SSH, batch)
 ──────────────────────────────                      ───────────────────────────
 designs/<d>/  spec, RTL, golden model, TB  ──push──►  flow/run.sh <d> <stages>
 site/         server + PDK profile                      sim_rtl   Xcelium
 flow/         stage scripts (bash/Tcl/SKILL)            syn       Genus
 bin/c2v       the bridge                                sim_syn   Xcelium + SDF
 mcp/          the same, as MCP tools                    pnr       Innovus
                                                          sim_pnr   Xcelium + SDF
 designs/<d>/build/  verdicts, reports,     ◄──pull──    snap      Innovus GUI (xvfb)
                     pictures, netlists                  oa        Virtuoso: def2oa, SKILL, strmout, ihdl
                                                          lvs, drc  PVS
                                                          pex       Quantus
                                                          spectre   Spectre (LVS netlist or DSPF)
```

Every remote step is a bash script piped through `ssh … bash -s`, and only
output after a marker line comes back. Login shells, banners and MOTDs don't
matter. Sources go up; results come down into `build/`, which is never sent
back. See [docs/flow.md](docs/flow.md).

## What's in the box

| Path | What |
|---|---|
| [`AGENTS.md`](AGENTS.md), [`CLAUDE.md`](CLAUDE.md) | the agent's operating manual (Codex reads the first, Claude Code imports it) |
| [`.agents/skills/`](.agents/skills) (mirrored to `.claude/skills/`) | `c2v-setup`, `c2v-design`, `c2v-implement`, `c2v-signoff`, `c2v-debug`, `c2v-report` |
| [`bin/c2v`](bin/c2v) | the CLI: `doctor discover new push run status wait log stop pull clean sh` |
| [`mcp/c2v_mcp.py`](mcp/c2v_mcp.py) | MCP server (`.mcp.json` for Claude Code, `.codex/config.toml` for Codex), with `view_image` for layouts |
| [`flow/`](flow) | the stages: bash, Genus/Innovus Tcl, Virtuoso SKILL, and Python-3.6 verdict and Spectre harnesses |
| [`designs/gcd/`](designs/gcd) | the example: spec, RTL, golden model, testbench, SDC, Spectre stimulus |
| [`site/`](site) | your server and PDK profile (git-ignored), with templates and a tested ams C35B3 example |
| [`tools/`](tools) | local: build report, waveform plots, KLayout GDS preview, skill mirroring |
| [`docs/`](docs) | [setup](docs/setup.md), [flow](docs/flow.md), [PDK profile](docs/pdk-profile.md), [traps](docs/traps.md), [agents](docs/agents.md), [integrations](docs/integrations.md) |
| [`.vscode/`](.vscode) | recommended extensions (agents, Verilog, Verible, Surfer waveforms, SKILL, Tcl) and c2v tasks |

## Requirements

- **Your machine:** Git (and Git Bash on Windows), OpenSSH, and Python 3.10+
  for the MCP server and plots (`pip install -r requirements.txt`).
- **The server:** Xcelium, Genus and Innovus for the digital flow; Virtuoso,
  PVS, Quantus and Spectre for the transistor-level stages; `xvfb-run` for
  pictures; any Python 3. Tested with Genus 22.1, Innovus 22.3, Xcelium 23.03,
  Virtuoso IC6.1.8, PVS 22.2, Quantus 21.2 and Spectre 23.1 on CentOS 7.
- **A PDK** with liberty, LEF, OpenAccess cells (layout and transistor
  schematics) and PVS decks. Tested: ams C35B3C0. Other kits need a profile
  ([docs/pdk-profile.md](docs/pdk-profile.md)).

## Limits, honestly

- One kit tested so far (ams C35B3). The scripts are generic, but a second kit
  will likely find assumptions. Issues and profiles are welcome.
- Block level. A chip with an I/O pad ring and dummy fill was done in the
  project this grew from, but isn't automated here yet. The lessons are in
  [docs/traps.md](docs/traps.md).
- PVS for LVS and DRC. Calibre or Pegasus would need one more stage script.
- Simulation and sign-off checks only. Nothing here claims working silicon.

## Your foundry's IP stays yours

GDS files, Virtuoso pictures, netlists, parasitics and your PDK profile live
in git-ignored folders (`designs/*/build/`, `site/`). The agent instructions
forbid committing them, and a test fails if any are tracked. The repository
itself contains no kit data: only scripts, a tested profile of file paths
and cell names, and scrubbed test fixtures.

## Related work

ChatEDA and MCP4EDA drive open-source flows (OpenROAD, Yosys). Cadence's and
Synopsys's own agents live inside their tools. SiliCAD's Analog_MCP drives an
analog Virtuoso flow over SSH. cadence-harness is a free,
bring-your-own-agent template for the licensed digital Cadence flow that
universities and companies already run. [docs/integrations.md](docs/integrations.md)
lists MCP servers and tools that work well alongside it (waveform MCPs,
KLayout, Verilator and Verible, live-Virtuoso bridges).

## Licence

MIT. Cadence, Virtuoso, Genus, Innovus, Xcelium, PVS, Quantus and Spectre
are trademarks of Cadence Design Systems. This project is not affiliated
with Cadence or ams OSRAM.
