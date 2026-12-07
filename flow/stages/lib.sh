# shellcheck shell=bash
# Helpers for the stage scripts (sourced, bash).
info() { echo "[INFO] $*"; }
fail() { echo "[ERROR] $*"; exit 1; }
need() { [ -s "$1" ] || fail "missing input $1 - run the stage that makes it first"; }
# Space-separated design-relative paths (globs allowed) -> absolute paths.
abs_files() {
  local f out=""
  for f in $1; do
    case $f in /*) ;; *) f=$C2V_DESIGN_DIR/$f ;; esac
    for g in $f; do [ -e "$g" ] || fail "no such file: $g"; out="$out $g"; done
  done
  echo "$out"
}
# Name of the design's OpenAccess library in Virtuoso.
oa_lib() { echo "${DESIGN_OA_LIB:-$(echo "${DESIGN_TOP}_LIB" | tr '[:lower:]' '[:upper:]')}"; }
# PVS may be installed apart from the `pvs` on PATH (some sites' is Pegasus's
# wrapper). Only the PVS stages put C2V_PVS_HOME first: its bin/ also holds
# tools (def2oa ...) that must not shadow Virtuoso's.
use_pvs() { [ -n "${C2V_PVS_HOME:-}" ] && export PATH=$C2V_PVS_HOME/bin:$PATH; need_tool pvs; }
# A tool that may live outside PATH.
need_tool() { command -v "$1" > /dev/null || fail "$1 is not on PATH on the server (site/env.sh can add it)"; }
