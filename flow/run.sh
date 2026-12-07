#!/usr/bin/env bash
# flow/run.sh <design> <stage...> - runs ON THE SERVER, from ~/$C2V_REMOTE.
# `c2v run` starts it detached. Each stage:
#   - runs in designs/<design>/build/work/<stage>/ (wiped first: no stale state)
#   - logs to   build/log/<stage>.log
#   - reports to build/rpt/<stage>_*  (removed before the stage runs)
#   - writes outputs to build/out/    (each stage removes its own first)
#   - ends with a verdict in build/status/<stage> (one line) and
#     build/status/<stage>.json, written by flow/py/c2v_summary.py
# The job stops at the first stage that does not PASS (WARN goes on).
set -uo pipefail

C2V_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$C2V_ROOT"
design=${1:?design}; shift
[ $# -ge 1 ] || { echo "no stages given"; exit 2; }

export C2V_ROOT C2V_FLOW=$C2V_ROOT/flow C2V_DESIGN=$design
export C2V_DESIGN_DIR=$C2V_ROOT/designs/$design
export C2V_BUILD=$C2V_DESIGN_DIR/build
ORDER="sim_rtl syn sim_syn pnr sim_pnr snap oa lvs drc pex spectre"

for f in site/site.env site/pdk.sh "designs/$design/design.sh"; do
  [ -f "$f" ] || { echo "[ERROR] missing $f (push it with c2v push $design)"; exit 2; }
done
set -a
. site/site.env
[ -f site/env.sh ] && . site/env.sh       # optional: module loads, PATH for the tools
. site/pdk.sh
. "designs/$design/design.sh"
set +a
export DESIGN_TOP=${DESIGN_TOP:-$design}

mkdir -p "$C2V_BUILD"/{work,out,rpt,log,img,status,wave}

for s in "$@"; do
  script=$C2V_FLOW/stages/$s.sh
  [ -f "$script" ] || { echo "[ERROR] no stage $s"; exit 2; }
  echo "===== $(date '+%F %T') $s"
  echo "RUNNING since $(date '+%F %T')" > "$C2V_BUILD/status/$s"
  rm -f "$C2V_BUILD/status/$s.json" "$C2V_BUILD"/rpt/${s}_* 2>/dev/null
  rm -rf "$C2V_BUILD/work/$s"; mkdir -p "$C2V_BUILD/work/$s"
  t0=$(date +%s)
  # A stage that runs away (a tool loop, a licence wait) is stopped, not left
  # to hold licences for hours: C2V_STAGE_TIMEOUT seconds (site.env), default 4 h.
  ( cd "$C2V_BUILD/work/$s" && timeout "${C2V_STAGE_TIMEOUT:-14400}" bash "$script" ) > "$C2V_BUILD/log/$s.log" 2>&1
  rc=$?
  [ $rc = 124 ] && echo "[ERROR] stage timed out after ${C2V_STAGE_TIMEOUT:-14400} s (C2V_STAGE_TIMEOUT)" >> "$C2V_BUILD/log/$s.log"
  python3 "$C2V_FLOW/py/c2v_summary.py" "$s" "$C2V_BUILD" --rc $rc --seconds $(( $(date +%s) - t0 )) ||
    echo "FAIL the verdict script crashed (see the job log: c2v log $design job)" > "$C2V_BUILD/status/$s"
  verdict=$(cut -d' ' -f1 "$C2V_BUILD/status/$s")
  echo "      $(head -1 "$C2V_BUILD/status/$s")"
  # Whatever came after this stage was built from its old outputs - unless
  # the stage only looks (snap takes pictures; spectre is a leaf).
  after=0
  case $s in snap|spectre) after=2 ;; esac
  for t in $ORDER; do
    if [ $after = 1 ] && [ -f "$C2V_BUILD/status/$t" ] && ! grep -q '^STALE' "$C2V_BUILD/status/$t"; then
      case " $* " in *" $t "*) ;; *) sed -i "1s/^/STALE (since $s reran) /" "$C2V_BUILD/status/$t" ;; esac
    fi
    [ "$t" = "$s" ] && [ $after = 0 ] && after=1
  done
  case $verdict in
    PASS|WARN) ;;
    *) echo "===== stopped: $s did not pass (c2v log $design $s)"; exit 1 ;;
  esac
done
echo "===== $(date '+%F %T') done"
