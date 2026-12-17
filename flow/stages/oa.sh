#!/usr/bin/env bash
# Virtuoso: Innovus's DEF -> a real OpenAccess layout (every standard cell
# bound to its transistor layout), pin labels for LVS, a stand-alone GDS, and
# a schematic of the block on the cells' symbols (the source side of LVS).
# Workspace: build/work/oa/ (cds.lib + the design's library), kept for lvs/pex.
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
for t in def2oa virtuoso strmout ihdl; do need_tool $t; done
top=$DESIGN_TOP; lib=$(oa_lib); export C2V_OALIB=$lib
: "${PDK_TECH_LIB:?set PDK_TECH_LIB in site/pdk.sh}" "${PDK_CELL_LIB:?set PDK_CELL_LIB in site/pdk.sh}"
need "$C2V_BUILD/out/$top.def"; need "$C2V_BUILD/out/${top}_pnr_lvs.v"
rm -f "$C2V_BUILD/out/$top.gds" "$C2V_BUILD/out/$top.gds.gz" "$C2V_BUILD"/img/oa_*.png

# --- 1. workspace ---------------------------------------------------------
{ echo "-- cds.lib written by cadence-harness (flow/stages/oa.sh)"
  [ -n "${PDK_CDS_LIB:-}" ] && echo "SOFTINCLUDE $PDK_CDS_LIB"
  for e in ${PDK_OA_LIBS:-}; do echo "DEFINE ${e%%=*} ${e#*=}"; done
  echo "DEFINE $lib ./$lib"
} > cds.lib
# A kit may need its own start-up files (.cdsinit, tech bindings, env files).
if [ -f "$C2V_ROOT/site/hooks/oa_init.sh" ]; then
  info "site hook: site/hooks/oa_init.sh"; bash "$C2V_ROOT/site/hooks/oa_init.sh"
fi

# --- 2. DEF -> OA layout -----------------------------------------------------
# -refViews abstract: def2oa places flipped (FS/S) cells by the bound view's
# bounding box. Real cell layouts often reach past the row height, so
# binding them shifts every flipped cell into the next row (VDD-VSS shorts).
# The abstracts are exactly one row tall; swap_layout.il rebinds afterwards.
def2oa -lib "$lib" -libPath "./$lib" -def "$C2V_BUILD/out/$top.def" \
       -refLibs "$PDK_CELL_LIB" -refViews abstract -techRefs "$PDK_TECH_LIB" \
       -view layout -logFile def2oa.log > /dev/null || true
grep -E "^\*?ERROR|^ERROR" def2oa.log && fail "def2oa reported errors (work/oa/def2oa.log)"
[ -d "$lib/$top/layout" ] || fail "def2oa made no $lib/$top/layout (work/oa/def2oa.log)"

skill() {  # run a SKILL script in batch; show what it printed
  # The CDS log echoes the script's source on \i lines (including its
  # printf("[ERROR]...") strings): only \o (output) and \e (error) lines count.
  virtuoso -nograph -replay "$C2V_FLOW/skill/$1" -log "$1.log" < /dev/null > /dev/null 2>&1 || true
  grep -E '^\\o \[(INFO|ERROR)\]|^\\e \*Error\*' "$1.log" | sed 's/^\\[oe] //' || true
  ! grep -qE '^\\o \[ERROR\]|^\\e \*Error\*' "$1.log" || fail "$1 failed (work/oa/$1.log)"
  grep -q '^\\o \[INFO\]' "$1.log" || fail "$1 printed nothing - did it run? (work/oa/$1.log)"
}
skill swap_layout.il
skill label_pins.il

# --- 3. OA -> GDS ------------------------------------------------------------
strmout -library "$lib" -topCell "$top" -view layout -strmFile "$C2V_BUILD/out/$top.gds" \
        ${PDK_LAYERMAP:+-layerMap "$PDK_LAYERMAP"} -convertPin geomAndText \
        -logFile strmout.log -summaryFile strmout.sum > /dev/null || true
need "$C2V_BUILD/out/$top.gds"
grep -E "ERROR" strmout.log && fail "strmout reported errors (work/oa/strmout.log)"
gzip -c "$C2V_BUILD/out/$top.gds" > "$C2V_BUILD/out/$top.gds.gz"
info "GDS: out/$top.gds ($(du -k "$C2V_BUILD/out/$top.gds" | cut -f1) kB)"

# --- 4. Verilog -> schematic (LVS source) ------------------------------------
cp "$C2V_BUILD/out/${top}_pnr_lvs.v" "${top}_ihdl.v"
cat > ihdl.param <<P
dest_sch_lib := $lib
ref_lib_list := $PDK_CELL_LIB
structural_views := 1
power_net := ${PDK_IHDL_POWER:-$(echo ${PDK_CELL_POWER_PINS:-VDD} | cut -d' ' -f1)}
ground_net := ${PDK_IHDL_GROUND:-$(echo ${PDK_CELL_GROUND_PINS:-VSS} | cut -d' ' -f1)}
log_file_name := ihdl.log
P
ihdl -NOCOPYRIGHT -cdslib cds.lib -PARAM ihdl.param "${top}_ihdl.v" < /dev/null > ihdl.out 2>&1 || true
[ -d "$lib/$top/schematic" ] || { tail -20 ihdl.out; fail "ihdl made no schematic (work/oa/ihdl.out)"; }
info "views: $(ls "$lib/$top" | tr '\n' ' ')"

# --- 5. pictures (optional: needs xvfb-run) ----------------------------------
if command -v xvfb-run > /dev/null; then
  xvfb-run -a -s "-screen 0 1700x1700x24" virtuoso -replay "$C2V_FLOW/skill/snap_layout.il" \
    -log snap_layout.log < /dev/null > /dev/null 2>&1 || true
  ls "$C2V_BUILD"/img/oa_*.png 2>/dev/null || info "no Virtuoso pictures (work/oa/snap_layout.log)"
fi
