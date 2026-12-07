#!/usr/bin/env bash
# Innovus (stylus): gates -> a placed, clocked, routed, checked block (flow/tcl/pnr.tcl).
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool innovus
need "$C2V_BUILD/out/${DESIGN_TOP}_syn.v"
rm -f "$C2V_BUILD/out/${DESIGN_TOP}_pnr"* "$C2V_BUILD/out/${DESIGN_TOP}".{def,lef} "$C2V_BUILD/out/${DESIGN_TOP}"_*.lib
rm -rf "$C2V_BUILD/rpt/pnr_timing"
innovus -stylus -no_gui -cpus "${C2V_CPUS:-4}" -files "$C2V_FLOW/tcl/pnr.tcl" -log innovus < /dev/null
need "$C2V_BUILD/out/${DESIGN_TOP}.def"
