#!/usr/bin/env bash
# PVS LVS: the GDS from the oa stage against a CDL netlist of its schematic,
# netlisted by si down to every cell's transistors. Pass: "MATCH".
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool si; use_pvs
top=$DESIGN_TOP; lib=$(oa_lib); oa=$C2V_BUILD/work/oa
: "${PDK_LVS_DECK:?set PDK_LVS_DECK in site/pdk.sh}"
need "$C2V_BUILD/out/$top.gds"; [ -f "$oa/cds.lib" ] || fail "run the oa stage first"

# Schematic -> CDL. auCdl needs `si -batch -command netlist` (not `nl`).
mkdir -p cdl
views=${PDK_CDL_VIEWS:-auCdl schematic}
cat > cdl/si.env <<S
simLibName = "$lib"
simCellName = "$top"
simViewName = "schematic"
simSimulator = "auCdl"
simNotIncremental = 't
simReNetlistAll = 't
simViewList = '($(for v in $views; do printf '"%s" ' "$v"; done))
simStopList = '("auCdl")
simNetlistHier = 't
hnlNetlistFileName = "$top.cdl"
resultsDir = ""
S
(cd cdl && si -batch -command netlist -cdslib "$oa/cds.lib" < /dev/null > si.out 2>&1) || true
[ -s "cdl/$top.cdl" ] || { tail -20 cdl/si.out; fail "si wrote no CDL (work/lvs/cdl/si.out)"; }
# The cells' global supplies (e.g. vdd!/gnd!) are the block's ring pins.
sedargs=()
for r in ${PDK_LVS_RENAME:-}; do sedargs+=(-e "s/${r%%=*}/${r#*=}/g"); done
if [ ${#sedargs[@]} -gt 0 ]; then sed "${sedargs[@]}" "cdl/$top.cdl" > "cdl/${top}_lvs.cdl"
else cp "cdl/$top.cdl" "cdl/${top}_lvs.cdl"; fi
[ -n "${PDK_LVS_CDL_EXTRA:-}" ] && cat "$PDK_LVS_CDL_EXTRA" >> "cdl/${top}_lvs.cdl"

# Control file: our report names, optional site lines, then the kit's deck.
{ echo "lvs_report_file \"$top.lvs.rep\";"
  echo "results_db -erc \"$top.erc.db\" -ascii;"
  [ -n "${PDK_LVS_PRE:-}" ] && cat "$PDK_LVS_PRE"
  echo "include \"$PDK_LVS_DECK\""
} > lvs.pvl
# Flat: kit cell layouts often carry well/substrate ties that their
# schematics lack, so cell-by-cell matching fails on pins.
pvs -lvs -rc_data -gds "$C2V_BUILD/out/$top.gds" -top_cell "$top" \
    -source_cdl "cdl/${top}_lvs.cdl" -source_top_cell "$top" \
    -spice "$top.ext.spi" ${PDK_PVS_LVS_OPTS:-} lvs.pvl < /dev/null > pvs.out 2>&1 || true
[ -f "$top.lvs.rep.cls" ] || { tail -30 pvs.out; fail "PVS wrote no comparison report"; }
cp "$top.lvs.rep.cls" "$C2V_BUILD/rpt/lvs_compare.rpt"
cp "$top.lvs.rep" "$C2V_BUILD/rpt/lvs_extract.rpt" 2>/dev/null || true
grep -m1 "Run Result" "$top.lvs.rep.cls"
