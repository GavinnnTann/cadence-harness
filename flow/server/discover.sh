# shellcheck shell=bash
# Runs on the server (piped by `c2v discover [dir...]`): a survey of the
# Cadence tools and PDK files, for filling in site/pdk.sh. Read-only.
# With no arguments, looks in the usual places and in env vars that end in
# _DIR, _HOME or _ROOT.
set -u
echo "# c2v discover on $(hostname) at $(date '+%F %T')"
echo "## tools"
for t in genus innovus xrun xmsim virtuoso def2oa strmout strmin ihdl si spectre quantus qrc pvs pegasus calibre tempus lec xvfb-run; do
  p=$(command -v $t 2>/dev/null) && printf '%-9s %s\n' $t "$p"
done
echo "## environment variables that look like install roots"
env | grep -E '^[A-Z0-9_]+(_DIR|_HOME|_ROOT|_PATH)=' | grep -vE '^(PWD|OLDPWD|HOME|MANPATH|LD_LIBRARY_PATH|PATH)=' | sort | head -60
roots=("$@")
if [ ${#roots[@]} -eq 0 ]; then
  for v in $(env | grep -E '^[A-Z0-9_]+(_DIR|_HOME|_ROOT)=' | cut -d= -f1); do
    d=${!v}; case $d in */PDK*|*/pdk*|*/kits*|*/design_kit*|*PDK*) roots+=("$d");; esac
  done
  for d in /opt/pdk /opt/pdks /tools/pdk /cad/pdk /eda/pdk /usr/local/pdk \
           $(ls -d /home/*/cad_tools/PDK /home/*/*/PDK 2>/dev/null); do
    [ -d "$d" ] && roots+=("$d")
  done
fi
echo "## searched: ${roots[*]:-(nothing found - run: c2v discover /path/to/pdks)}"
[ ${#roots[@]} -gt 0 ] || exit 0
list() {  # list <title> <find args...>
  local title=$1; shift
  echo "## $title"
  find "${roots[@]}" -maxdepth 9 "$@" 2>/dev/null | sort | head -40
}
echo "## PDK top folders"; for r in "${roots[@]}"; do ls -d "$r"/*/ 2>/dev/null | head -20; done
list "liberty timing libraries (.lib) - pick slow/typ/fast for PDK_LIB_*" -name '*.lib' -size +20k
list "LEF (tech and cells) - PDK_LEF" -name '*.lef'
list "QRC tech files - PDK_QRC_TECH, and their folder for PDK_QRC_DIR" -name 'qrcTechFile'
list "cap tables - PDK_CAP_TABLE" -iname '*.captable*'
list "cell Verilog models - PDK_VERILOG" \( -name '*.v' -o -name '*.vlib' \) -path '*erilog*'
list "cds.lib files - PDK_CDS_LIB" -name 'cds.lib'
list "stream layer maps - PDK_LAYERMAP" \( -name '*.layermap' -o -name '*.map' -path '*tream*' \)
list "PVS rule decks - PDK_LVS_DECK, PDK_DRC_DECK" \( -name '*.pvl' -o -name '*.rul' -path '*pvs*' \)
list "Calibre rule decks (not wired into this flow yet)" \( -name '*.cal' -o -name '*calibre*.rul' \)
list "Spectre models - PDK_SPECTRE_INCLUDES" \( -name '*.scs' -path '*spectre*' \) -size +2k
echo "## OpenAccess libraries (folders holding a cdsinfo.tag) - PDK_TECH_LIB, PDK_CELL_LIB, PDK_OA_LIBS"
find "${roots[@]}" -maxdepth 7 -name cdsinfo.tag 2>/dev/null | sed 's|/cdsinfo.tag$||' | sort | head -40
echo "## site names in LEF (PDK_SITE) and routing layers (PDK_ROUTING_LAYERS)"
for f in $(find "${roots[@]}" -maxdepth 9 -name '*.lef' 2>/dev/null | head -8); do
  s=$(grep -E '^\s*SITE\s' "$f" | awk '{print $2}' | sort -u | tr '\n' ' ')
  l=$(awk '/^\s*LAYER /{n=$2} /TYPE ROUTING/{print n}' "$f" | sort -u | tr '\n' ' ')
  [ -n "$s$l" ] && echo "$f: sites [$s] routing layers [$l]"
done
