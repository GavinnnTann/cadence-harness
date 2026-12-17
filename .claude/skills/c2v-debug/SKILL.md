---
name: c2v-debug
description: Diagnose a cadence-harness stage that did not PASS, or a run that hangs - read the verdict, find the first real error in the tool log, check the known traps, fix the source and rerun from the failed stage. Use whenever c2v status shows FAIL, WARN or STALE, a job runs far longer than usual, or the user reports a broken run.
---

# c2v-debug

1. **Read the verdict.** Run `bin/c2v status <d>`. The bracketed text is the
   reason. `bin/c2v status <d> --json` gives `problems`, `warnings` and
   `metrics`.
2. **Find the first error, not the last.** Run
   `bin/c2v log <d> <stage> 40 'ERROR|Error|\*E,|\*F,|FAIL|MISMATCH'`. Tools
   cascade, so the first error is the cause. For more context, use
   `bin/c2v sh 'grep -n -m3 -B5 -A5 "<pattern>" designs/<d>/build/log/<stage>.log'`.
   Tool working folders: `designs/<d>/build/work/<stage>/` on the server.
3. **Check `docs/traps.md`.** Each entry there looked like a design bug and
   wasn't.
4. **Decide where the fault is:**
   - spec or RTL (simulations disagree with the golden model);
   - design settings (`design.sh`, SDC);
   - PDK profile (`site/pdk.sh`): paths, names, layers;
   - flow (`flow/`): a real bug. Fix it for every design and rerun `gcd`.
5. **Fix the source locally, then rerun from the failed stage:**
   `bin/c2v run <d> <stage> <later stages...>`.
6. **Hangs:** if a stage has run far longer than its usual time, check
   `bin/c2v sh 'ps -u $USER -o pid,etime,pcpu,args | grep -E "genus|innovus|virtuoso|pvs|spectre|quantus|xrun"'`.
   A tool at 100 % CPU whose log repeats itself is looping, usually a script
   bug (for example a Tcl proc named like a tool command). A tool at 0 % is
   usually waiting for a licence or for input. `bin/c2v stop <d>` kills the
   job.
7. Report to the user what failed, the cause you found, the fix, and the new
   verdict. If you could not find the cause, say so and show the first error.
