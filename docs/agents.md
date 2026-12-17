# Working with an agent

cadence-harness is built to be driven in plain language. The agent reads
`AGENTS.md` (Codex reads it directly; Claude Code through `CLAUDE.md`), picks
up the skills in `.agents/skills/` or `.claude/skills/`, and uses `bin/c2v`
or the `c2v` MCP server.

## Things to ask

**Getting started**

- "Set up cadence-harness for my server `myeda`. The PDK is somewhere under `/cad/pdk`."
- "Run the gcd example end to end and show me the layout."

**New designs**

- "Make an 8-bit UART transmitter, 115200 baud from a 50 MHz clock, with a
  ready/valid input. Take it to an LVS-clean layout."
- "Design a 4-tap FIR filter with 8-bit signed coefficients loaded over a
  simple write port. Check it against a Python model."
- "Make a 16-bit LFSR-based PRBS generator, then show me the waveforms."

**Changing and closing**

- "gcd fails setup timing at 100 MHz. Fix it without changing the interface."
- "Make the block narrower and taller: 2:1 aspect ratio, inputs on the bottom."
- "Run Spectre on the extracted netlist and compare the power with the schematic."
- "Why did LVS fail?"

**Reporting**

- "Write up the results for my report: area, timing, power, sign-off status,
  and pictures."

## What a good run looks like

1. The agent writes the spec into `designs/<d>/README.md`, and asks you
   about anything that changes the interface.
2. RTL, a Python golden model and a self-checking testbench. `sim_rtl`
   passes, and then the agent shows that the testbench can fail (a mutation
   test).
3. `syn sim_syn pnr sim_pnr snap`: numbers and pictures.
4. `oa lvs drc pex spectre`: sign-off verdicts, with any DRC waivers
   explained.
5. A summary that leads with the verdicts and says what was not checked.

## Rules the agent follows

These are in `AGENTS.md`, and worth knowing yourself:

- It never asks for your password. SSH keys only.
- It only touches its own workspace on the server.
- It only reports what the verdict files say, never its own reading of a
  log.
- It never commits GDS, Virtuoso pictures or anything else from `build/`:
  those contain the foundry's IP.

## Claude Code and Codex differences

| | Claude Code | Codex |
|---|---|---|
| Instructions | `CLAUDE.md` → `@AGENTS.md` | `AGENTS.md` |
| Skills | `.claude/skills/` (a copy of `.agents/skills/`) | `.agents/skills/` |
| MCP config | `.mcp.json` (approve once) | `.codex/config.toml` (trusted projects), or `~/.codex/config.toml` |
| Long jobs | `bin/c2v wait` in a Bash call with a 10-minute timeout, repeated | the same, or the MCP `wait` tool |
| Pictures | reads PNGs from `designs/<d>/build/img/` | the MCP `view_image` tool |

To change a skill, edit `.agents/skills/` and run `python tools/sync_skills.py`.
