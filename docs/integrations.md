# Other tools and MCP servers worth knowing

cadence-harness deliberately needs nothing on the server beyond the Cadence
tools: everything is batch mode over SSH, and the agent runs locally. The
projects below can add to that. They were surveyed in December 2026; check
each one's status before you rely on it.

**Verdicts:** *recommended* means it fits the design and adds something real;
*optional* means it's useful in some setups; *related* means worth knowing
about, but not something to install for this.

## Live Cadence sessions (MCP and bridges)

c2v runs every tool in batch, which is reproducible and needs nothing new on
the server. Bridges into a *live* Virtuoso, Innovus or Xcelium session are
useful for interactive work, such as exploring a layout or poking a
simulation. They usually need a newer Python on the server, or a socket or
tunnel.

| Project | What it does | Needs | Verdict |
|---|---|---|---|
| [skillbridge](https://github.com/unihd-cag/skillbridge) (LGPL-3.0) | The standard Python ↔ running Virtuoso bridge | Python ≥ 3.8 on the server (pin `skillbridge==1.5.1` for 3.6/3.7), Virtuoso running | optional |
| [virtuoso-agent-bridge](https://github.com/cottman99/virtuoso-agent-bridge) (MIT, alpha) | Schematic, layout, Maestro and Spectre through SKILL, from a laptop over SSH | running Virtuoso; Python ≥ 3.9 on the server | optional |
| [raghav8218/virtuoso-mcp](https://github.com/raghav8218/virtuoso-mcp) (MIT) | `eval_skill`, schematic checks, Spectre/OCEAN runs | running Virtuoso | related |
| [xcelium-mcp](https://github.com/hslee-cmyk/xcelium-mcp) (MIT) | A Tcl bridge inside xmsim/SimVision, reached over an SSH tunnel | Python ≥ 3.10 locally; Tcl only on the server | optional: interactive debugging of a simulation |
| [Innovus_MCP](https://github.com/NoDevButLLM/Innovus_MCP) (no licence) | A live Innovus in tmux, with query and mutate tools kept apart and human takeover | Python ≥ 3.11 and tmux on the server | related (a good design to borrow) |
| [SiliCAD/Analog_MCP](https://github.com/SiliCAD/Analog_MCP) (MIT) | Local MCP driving a remote EDA host over SSH; analog flow on Virtuoso with Calibre and Eldo | Python ≥ 3.10 locally | related: the closest prior art, analog-focused |
| [si-view/via](https://github.com/si-view/via) | A SKILL bridge in Rust over a Unix socket, static binaries, with a VS Code extension | nothing on the server | optional, for old servers |

Cadence offers no general Python API for Virtuoso. SKILL, run in batch with
`virtuoso -nograph -replay`, is what `flow/skill/` uses.

## Waveforms and layouts, locally

| Project | What it does | Verdict |
|---|---|---|
| [Surfer](https://surfer-project.org/) (`surfer-project.surfer`) / [VaporView](https://marketplace.visualstudio.com/items?itemName=lramseyer.vaporview) | Open VCD/FST waveforms inside VS Code: `c2v pull <d> --wave`, then open `build/wave/*.vcd` | **recommended** |
| [wave-mcp](https://github.com/Tencent/wave-mcp) (Apache-2.0) / [waveform-mcp](https://github.com/jiegec/waveform-mcp) (MIT) | Let the agent query a VCD (values at times, edges) instead of reading pictures | **recommended** for debugging failing simulations |
| [KLayout](https://www.klayout.de/) (`pip install klayout`) | GDS viewing; `tools/c2v_gds.py` renders a preview with it | **recommended** |
| [klayout-mcp](https://github.com/aycandv/klayout-mcp) | Read-only GDS queries for agents | optional |

gdstk, an earlier choice for GDS work in Python, was archived in October
2026. Prefer the klayout package.

## RTL quality, before the server sees it

| Tool | What it does | Verdict |
|---|---|---|
| [Verilator](https://github.com/verilator/verilator) `--lint-only -Wall` | Fast lint: width mismatches, latches, unused signals | **recommended** |
| [Verible](https://github.com/chipsalliance/verible) (`chipsalliance.verible`) | SystemVerilog lint, format and language server | **recommended** |
| [Icarus Verilog](https://github.com/steveicarus/iverilog) | A quick local simulation of a testbench | optional |
| [slang-mcp](https://github.com/Bigyin1/slang-mcp), [mcp-verilog](https://github.com/zesun33/mcp-verilog) | The above as MCP tools | optional |
| [Yosys](https://github.com/YosysHQ/yosys) | Quick synthesis sanity checks without a licence | optional |

## VS Code extensions

`.vscode/extensions.json` recommends: Claude Code (`anthropic.claude-code`),
Codex (`openai.chatgpt`), Verilog-HDL/SystemVerilog (`mshr-h.veriloghdl`),
Verible (`chipsalliance.verible`), Surfer (`surfer-project.surfer`), SKILL
(`herbertagosto.skillherb`) and Tcl (`rashwell.tcl`).

## Open-source flows (if you have no Cadence licence)

[OpenROAD](https://github.com/The-OpenROAD-Project/OpenROAD) with its
[MCP server](https://github.com/The-OpenROAD-Project/OpenROAD-MCP),
LibreLane/OpenLane, and [MCP4EDA](https://github.com/NellyW8/MCP4EDA)
(Yosys, Icarus, OpenLane and KLayout) are the open counterparts.
cadence-harness targets the licensed Cadence flow that universities and
companies already run.

## Related work

- ChatEDA ([arXiv 2308.10204](https://arxiv.org/abs/2308.10204)): an LLM
  driving OpenROAD. MCP4EDA ([arXiv 2507.19570](https://arxiv.org/abs/2507.19570)).
- Vendor agents: Cadence's ChipStack / JedAI agents and Synopsys
  AgentEngineer are commercial, in-tool agents. cadence-harness is a free,
  bring-your-own-agent template for the tools you already license, and
  doesn't compete with them.
