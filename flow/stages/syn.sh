#!/usr/bin/env bash
# Genus: RTL -> gates on the PDK's standard cells (flow/tcl/syn.tcl).
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool genus
rm -f "$C2V_BUILD/out/${DESIGN_TOP}_syn".*
genus -batch -files "$C2V_FLOW/tcl/syn.tcl" -log genus < /dev/null
need "$C2V_BUILD/out/${DESIGN_TOP}_syn.v"
