# shellcheck shell=bash
# Runs on the server (piped by `c2v doctor`, cwd ~/$C2V_REMOTE): are the tools
# there, and does the PDK profile point at files that exist?
set -u
ok=1
printf '  host %s, %s, python3 %s\n' "$(hostname)" "$(uname -sr)" "$(python3 --version 2>&1 | cut -d' ' -f2)"
[ -f site/env.sh ] && { set -a; . site/env.sh; set +a; }
[ -f site/site.env ] && { set -a; . site/site.env; set +a; }
for t in genus innovus xrun virtuoso def2oa strmout ihdl si pvs quantus spectre xvfb-run python3 make; do
  p=$(command -v $t 2>/dev/null)
  [ $t = pvs ] && [ -n "${C2V_PVS_HOME:-}" ] && p=$(ls "$C2V_PVS_HOME/bin/pvs" 2>/dev/null)
  case $t in genus|innovus|xrun) need=required;; *) need=optional;; esac
  if [ -n "$p" ]; then printf '  ok   %-9s %s\n' $t "$p"
  elif [ $need = required ]; then printf '  MISS %-9s (required for the digital flow)\n' $t; ok=0
  else printf '  opt  %-9s not on PATH (needed only for its stage)\n' $t; fi
done
if [ -z "${C2V_PVS_HOME:-}" ] && p=$(command -v pvs 2>/dev/null) && echo "$p" | grep -qi pegasus; then
  echo "  note pvs on PATH is Pegasus's wrapper. If PVS itself is installed elsewhere, set C2V_PVS_HOME in site/site.env"
fi
echo "== PDK profile (site/pdk.sh)"
if [ ! -f site/pdk.sh ]; then echo "  MISS site/pdk.sh"; exit 1; fi
set -a; . site/pdk.sh; set +a
miss=0; seen=0
for v in PDK_LIB_SYN PDK_LIB_SLOW PDK_LIB_FAST PDK_LEF PDK_QRC_TECH PDK_CAP_TABLE PDK_VERILOG \
         PDK_LAYERMAP PDK_LVS_DECK PDK_DRC_DECK PDK_QRC_DIR PDK_CDS_LIB; do
  val=${!v:-}
  [ -z "$val" ] && continue
  for f in $val; do
    seen=$((seen+1))
    if [ -e "$f" ]; then :; else printf '  MISS %-14s %s\n' "$v" "$f"; miss=$((miss+1)); fi
  done
done
for v in PDK_SITE PDK_ROUTING_LAYERS PDK_LIB_SLOW PDK_LEF; do
  [ -n "${!v:-}" ] || { printf '  MISS %s is empty (required)\n' $v; miss=$((miss+1)); }
done
if [ $miss = 0 ]; then echo "  ok   $seen file paths in the profile exist"; else ok=0; fi
for e in ${PDK_OA_LIBS:-}; do d=${e#*=}; d=$(eval echo "$d"); [ -d "$d" ] || { echo "  MISS OA library ${e%%=*}: $d"; ok=0; }; done
touch .c2v_write_test 2>/dev/null && rm -f .c2v_write_test && echo "  ok   ~/${PWD#$HOME/} is writable" || { echo "  FAIL cannot write in $PWD"; ok=0; }
[ $ok = 1 ]
