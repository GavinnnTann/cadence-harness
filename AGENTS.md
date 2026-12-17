# AGENTS.md: operating manual for AI agents in cadence-harness

You are working in **cadence-harness**. Users describe a digital block in plain
language, and you carry it from RTL to a sign-off-checked layout, using the
Cadence tools on a remote Linux server. You edit files here, on the user's
machine. `bin/c2v` ships the sources to the server, runs the tools there,
and brings back verdicts, reports and pictures.

Read this file once per session. The skills in `.agents/skills/` (Codex) and
`.claude/skills/` (Claude Code) hold step-by-step procedures:

| Skill | Use it when |
|---|---|
| `c2v-setup` | first run on a machine or server: SSH, `site/`, the PDK profile |
| `c2v-design` | turning a request into a spec, RTL, a golden model and a self-checking testbench |
| `c2v-implement` | synthesis, place and route, gate-level simulation, timing closure |
| `c2v-signoff` | Virtuoso, LVS, DRC, extraction, Spectre |
| `c2v-debug` | any stage that does not PASS |
| `c2v-report` | showing the user what was built, with pictures |

## 1. Start of every session

1. Run `bin/c2v doctor`. If it fails at `site/` or `ssh`, follow `c2v-setup`.
   Do not guess server names or paths.
2. Run `bin/c2v list` to see which designs exist here and on the server.

## 2. Hard rules

- **Never ask for, type, store or echo a password, token or passphrase.**
  c2v uses SSH keys only (`ssh -o BatchMode=yes`). If SSH asks for a password,
  stop and send the user to `docs/setup.md`.
- **Stay inside the workspace.** On the server, touch only `~/$C2V_REMOTE`
  (see `site/site.env`). Never modify the PDK, the tool installs, or other
  folders in the user's home. `bin/c2v sh` already runs inside the workspace;
  don't `cd ..` out of it.
- **Sources go up, results come down.** Edit files locally, then
  `bin/c2v run` (which pushes first). Never write files into
  `designs/*/build/` by hand, and never copy a pulled output back to the
  server.
- **Never commit or publish kit content.** GDS files, Virtuoso pictures
  (`img/oa_*`), DSPF/CDL netlists and anything else under `build/` contain
  the foundry's cell layouts and models, which are usually under NDA. `build/`
  and `site/` are git-ignored; keep it that way. Innovus pictures
  (`img/pnr_*`) show only cell outlines and routing.
- **Licences are shared.** Don't leave jobs running that nobody will read.
  `bin/c2v stop <design>` kills a run. Stages time out after
  `C2V_STAGE_TIMEOUT` (default 4 h).
- **Don't edit `flow/` for one design's sake.** Per-design choices go in
  `designs/<d>/design.sh`, and per-PDK choices in `site/pdk.sh`. Change
  `flow/` only to fix a bug or add a capability for every design. Say so
  when you do, and rerun the example design (`gcd`) afterwards.
- **No silicon claims.** Everything here is simulation and sign-off
  checking. Say "LVS-clean layout", not "working chip".

## 3. The loop

```
request -> designs/<d>/README.md (spec) -> rtl/ + tb/ (golden model, self-checking TB)
        -> c2v run <d> sim_rtl        until TB PASS
        -> c2v run <d> syn sim_syn pnr sim_pnr snap
        -> c2v run <d> oa lvs drc pex spectre
        -> c2v pull <d>; look at build/img/*.png; report
```

Commands (run from the repo root; on Windows, in Git Bash):

| Command | What it does |
|---|---|
| `bin/c2v new <d>` | scaffold `designs/<d>` from `flow/template` |
| `bin/c2v run <d> <stage...> [NAME=value...]` | push, then start the stages detached; returns at once |
| `bin/c2v wait <d> [seconds]` | block until the job ends (default 540 s, which fits a 10-minute tool call), then print the verdicts. Exit 124: still running, call it again |
| `bin/c2v status <d> [--json]` | one verdict line per stage |
| `bin/c2v log <d> <stage\|job> [lines] [regex]` | the end of a log, or the lines matching a regex |
| `bin/c2v pull <d> [--out] [--wave]` | bring `build/{status,rpt,log,img}` home (plus outputs, plus VCD) |
| `bin/c2v sh '<cmd>'` | a shell command in the server workspace (read-only investigation) |

Stages, in order: `sim_rtl syn sim_syn pnr sim_pnr snap oa lvs drc pex spectre`.
Groups: `front` (sim_rtl syn sim_syn), `impl` (syn sim_syn pnr sim_pnr),
`signoff` (oa lvs drc pex), `all` (sim_rtl..pex, snap included; spectre runs separately). A job stops at the first
stage that does not pass. When a stage reruns, every later stage is marked
`STALE`. Typical times for the example: front about 1 min, pnr about 2 min,
signoff about 2 min.

Useful overrides for one run: `C2V_SPECTRE_VIEW=pex` (post-layout Spectre),
`C2V_DRC_GDS=/path/x.gds` (DRC another GDS), `DESIGN_UTIL=0.5`,
`DESIGN_SYN_EFFORT=high`.

## 4. What counts as a pass

Trust **only** `build/status/<stage>` (one line) and `<stage>.json`, written
by `flow/py/c2v_summary.py`. Each verdict rests on explicit evidence:

| Stage | PASS means |
|---|---|
| sim_* | the testbench printed `TB PASS`, with no xrun `*E`/`*F` and no SDF errors |
| syn | reports exist, no unresolved references (negative slack is only WARN; pnr decides) |
| pnr | setup and hold WNS ≥ 0, `No DRC violations`, connectivity `Found no problems`, antenna `No Violations Found` |
| oa | GDS written, pins labelled, schematic made |
| lvs | `Run Result : MATCH` |
| drc | no results outside `PDK_DRC_WAIVE` / `DESIGN_DRC_WAIVE` |
| pex | DSPF holds parasitics |
| spectre | `SPECTRE PASS`: every expected output right after every clock edge |

Never report a stage as passed from your own reading of a log. If the
verdict says FAIL or WARN, say so, and quote it. A WARN must be explained
to the user.

**A testbench must be able to fail.** After writing one, corrupt one
expected value (or the RTL) once, see `TB FAIL`, then restore it. Do the
same for any new checker.

## 5. Where things live

| Path | What | Who edits |
|---|---|---|
| `designs/<d>/design.sh` | top, files, clock, utilisation, pins, waivers, Spectre stimulus | you, per design |
| `designs/<d>/README.md` | the spec: ports, timing, behaviour | you, from the user's words |
| `designs/<d>/rtl/`, `tb/`, `constraints/`, `spectre/` | design sources | you |
| `designs/<d>/build/` | everything the tools wrote (git-ignored) | only `c2v pull` |
| `site/site.env` | server alias, workspace, CPUs, PVS location | the user, with `c2v-setup` |
| `site/pdk.sh` | every process-specific value (`docs/pdk-profile.md`) | `c2v-setup` |
| `site/hooks/oa_init.sh` | optional kit start-up for Virtuoso | `c2v-setup` |
| `flow/stages/*.sh` | one script per stage (bash, runs on the server) | fixes for all designs only |
| `flow/tcl/` | Genus and Innovus scripts | same |
| `flow/skill/` | Virtuoso SKILL (batch) | same |
| `flow/py/` | verdicts, Spectre harness; **Python 3.6, stdlib only** (servers are old) | same |
| `tools/` | local helpers: report, waveforms, GDS preview | anyone |
| `mcp/c2v_mcp.py` | the MCP server: the same operations as tools | anyone |

## 6. Writing code that runs on the server

- **Bash** (`flow/stages`): `set -euo pipefail`, and `fail "message"` from
  `lib.sh`. Never prompt. Every file stays LF (`.gitattributes`); `c2v push`
  refuses CRLF.
- **Tcl** (Genus, Innovus): **never name a proc like a tool command**. A
  proc named `syn_map` replaces Genus's `syn_map`, then calls itself forever.
  Prefix every proc with `c2v_`. Read settings with `c2v_env`, `c2v_list`
  and `c2v_files` from `flow/tcl/common.tcl`.
- **SKILL** (`virtuoso -nograph -replay x.il`): the CDS log echoes the
  script's source on `\i` lines, so only `\o` (output) and `\e` (error)
  lines mean anything. Print `[INFO]:` and `[ERROR]:` lines and keep
  parentheses balanced (`tests/test_skill.py` checks this). Read settings
  with `getShellEnvVar`.
- **Python on the server:** 3.6, standard library only. No f-strings with
  `=`, no dataclasses, no walrus.

## 7. Reporting to the user

- After a run, `bin/c2v pull <d>`. Look at `designs/<d>/build/img/*.png`
  yourself (they are ordinary PNG files) before describing a layout.
- `python tools/c2v_report.py <d>` writes `designs/<d>/build/REPORT.md`:
  every stage's verdict, the key numbers, and the pictures.
- Lead with the verdicts and numbers: slack, area, power, LVS result, DRC
  result. Then say what is not verified (corners not run, no silicon).

## 8. When something fails

Use the `c2v-debug` skill. In short:

1. `bin/c2v status <d>`, then `bin/c2v log <d> <stage> 80 'ERROR|Error|\*E,|FAIL'`.
2. Check `docs/traps.md` first: most failures there looked like design bugs
   and weren't.
3. Fix the source, rerun **from the failed stage**, and then everything after
   it.
4. If a tool behaves oddly (it hangs, or a stage runs far longer than
   usual), check `bin/c2v status`. A runaway Genus or Innovus is usually a
   script bug, not a hard design.
