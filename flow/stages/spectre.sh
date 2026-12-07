#!/usr/bin/env bash
# Spectre: the block at transistor level, driven cycle by cycle from the
# design's own stimulus, with every expected output checked after every
# clock edge (flow/py/c2v_spectre.py).
#   C2V_SPECTRE_VIEW=schematic (default): the CDL netlist LVS just matched
#                    against the layout - the very transistors in the GDS
#   C2V_SPECTRE_VIEW=pex: Quantus's DSPF, with every wire's R and C
#   design.sh: DESIGN_SPECTRE_STIM (a command that writes stimulus.json here)
#   pdk.sh:    PDK_SPECTRE_INCLUDES PDK_SUPPLY_VOLTAGE PDK_SPECTRE_MODEL_MAP PDK_SPECTRE_DROP_MODELS
# Why not si's Spectre netlister: on some installs it exits in batch without
# a word; the LVS netlist is already transistor-level SPICE, and checked.
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool spectre
top=$DESIGN_TOP
: "${PDK_SPECTRE_INCLUDES:?set PDK_SPECTRE_INCLUDES in site/pdk.sh}"
: "${DESIGN_SPECTRE_STIM:?set DESIGN_SPECTRE_STIM in design.sh (a command that writes stimulus.json)}"
rm -f "$C2V_BUILD/rpt/spectre_results.json"

view=${C2V_SPECTRE_VIEW:-schematic}
case $view in
  schematic) src=$C2V_BUILD/work/lvs/cdl/${top}_lvs.cdl; need "$src" ;;
  pex)       src=$C2V_BUILD/out/$top.dspf; need "$src" ;;
  *) fail "C2V_SPECTRE_VIEW must be schematic or pex" ;;
esac
info "view: $view ($src)"
python3 "$C2V_FLOW/py/c2v_spectre.py" dut "$src" "$top"

# Models, in the kit's order ("|"-separated entries: "path [section=x]").
echo "simulator lang=spectre" > models.scs
IFS='|' read -r -a incs <<< "$PDK_SPECTRE_INCLUDES"
for i in "${incs[@]}"; do
  set -- $i; f=$1; shift
  echo "include \"$f\" $*" >> models.scs
done

eval "$DESIGN_SPECTRE_STIM" || fail "DESIGN_SPECTRE_STIM failed"
[ -s stimulus.json ] || fail "DESIGN_SPECTRE_STIM wrote no stimulus.json"
python3 "$C2V_FLOW/py/c2v_spectre.py" make stimulus.json
spectre +aps -64 +mt="${C2V_CPUS:-4}" tb.scs -raw tb.raw +log spectre.log < /dev/null > spectre.out 2>&1 || {
  grep -E "ERROR|Error" spectre.log | head -10; fail "Spectre failed (work/spectre/spectre.log)"; }
rc=0
python3 "$C2V_FLOW/py/c2v_spectre.py" check || rc=$?
cp results.json "$C2V_BUILD/rpt/spectre_results.json"
exit $rc
