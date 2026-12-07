#!/usr/bin/env bash
# Innovus GUI on a virtual display: pictures of the routed block -> build/img/.
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool innovus; need_tool xvfb-run
[ -d "$C2V_BUILD/work/pnr/${DESIGN_TOP}_final.dat" ] || [ -d "$C2V_BUILD/work/pnr/${DESIGN_TOP}_final" ] ||
  fail "no Innovus database - run pnr first"
rm -f "$C2V_BUILD"/img/pnr_*.png
xvfb-run -a -s "-screen 0 1600x1200x24" innovus -stylus -files "$C2V_FLOW/tcl/snap.tcl" -log snap < /dev/null
ls "$C2V_BUILD"/img/pnr_*.png
