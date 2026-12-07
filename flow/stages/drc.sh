#!/usr/bin/env bash
# PVS DRC of the GDS with the kit's deck, and a per-rule summary in
# rpt/drc_summary.rpt. Verdict: c2v_summary.py, after PDK_DRC_WAIVE/DESIGN_DRC_WAIVE.
#   C2V_DRC_GDS=/path/to/other.gds  checks another GDS (e.g. one with dummy fill)
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
use_pvs
top=$DESIGN_TOP
: "${PDK_DRC_DECK:?set PDK_DRC_DECK in site/pdk.sh}"
gds=${C2V_DRC_GDS:-$C2V_BUILD/out/$top.gds}; need "$gds"
{ echo "results_db \"$top.drc.db\" -ascii;"
  [ -n "${PDK_DRC_PRE:-}" ] && cat "$PDK_DRC_PRE"
  echo "include \"$PDK_DRC_DECK\""
} > drc.pvl
pvs -drc -gds "$gds" -top_cell "$top" ${PDK_PVS_DRC_OPTS:-} drc.pvl < /dev/null > pvs.out 2>&1 || true
grep -q "Total DRC Results" pvs.out || { tail -30 pvs.out; fail "PVS DRC did not finish"; }
{ echo "gds $gds"
  grep "Total DRC Results" pvs.out
  grep -E "Rule Check .* finished, [0-9]+ error" pvs.out | grep -v ", 0 error" \
    | sed -E 's/ *Rule Check (.*) finished, ([0-9]+) error.*/\2 \1/' | sort -rn
} > "$C2V_BUILD/rpt/drc_summary.rpt"
cat "$C2V_BUILD/rpt/drc_summary.rpt"
