#!/usr/bin/env bash
# Xcelium: the design's testbench on the RTL, on Genus's netlist, or on
# Innovus's netlist with its SDF.   sim.sh rtl|syn|pnr   (cwd: build/work/sim_<kind>)
# The testbench must print "TB PASS" or "TB FAIL" (see flow/template/tb).
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
kind=${1:?rtl, syn or pnr}
top=$DESIGN_TOP

tb_files=$(abs_files "$DESIGN_TB_FILES")
[ -n "$tb_files" ] || fail "DESIGN_TB_FILES is empty in design.sh"

# Golden vectors etc.: DESIGN_TB_PREP runs here, in the work folder, so the
# testbench can $readmemh("vectors.mem") by a relative name.
if [ -n "${DESIGN_TB_PREP:-}" ]; then
  info "prep: $DESIGN_TB_PREP"
  eval "$DESIGN_TB_PREP" || fail "DESIGN_TB_PREP failed"
fi

args=(-64bit -sv -timescale 1ns/1ps -access +rwc -top "${DESIGN_TB:-tb_$top}"
      -define "DUMP_VCD=\"$C2V_BUILD/wave/$kind.vcd\"" -xmlibdirname "xcelium_$kind.d")
case $kind in
  rtl) args+=($(abs_files "$DESIGN_RTL")) ;;
  syn|pnr)
    if [ $kind = syn ]; then net=$C2V_BUILD/out/${top}_syn.v; sdf=$C2V_BUILD/out/${top}_syn.sdf
    else                     net=$C2V_BUILD/out/${top}_pnr.v; sdf=$C2V_BUILD/out/${top}_pnr.sdf; fi
    need "$net"; need "$sdf"
    for v in $PDK_VERILOG; do need "$v"; args+=(-v "$v"); done
    args+=("$net" -define GATE_LEVEL -define "SDF_FILE=\"$sdf\"")
    ;;
  *) fail "unknown kind $kind" ;;
esac
args+=($tb_files ${DESIGN_XRUN_OPTS:-})

info "xrun ${args[*]}"
rc=0
xrun "${args[@]}" -l "$C2V_BUILD/log/xrun_$kind.log" < /dev/null || rc=$?
grep -q "TB PASS" "$C2V_BUILD/log/xrun_$kind.log" || fail "no 'TB PASS' in the simulation log (xrun exit $rc)"
exit $rc
