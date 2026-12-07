#!/usr/bin/env bash
# Quantus: parasitic extraction from the LVS run's database -> out/<top>.dspf
# (every wire's R, and its C to ground and to neighbours).
set -euo pipefail
. "$C2V_FLOW/stages/lib.sh"
need_tool quantus
top=$DESIGN_TOP
: "${PDK_QRC_DIR:?set PDK_QRC_DIR (Quantus technology folder) in site/pdk.sh}"
[ -d "$C2V_BUILD/work/lvs/svdb" ] || fail "no PVS svdb - run lvs first"
rm -f "$C2V_BUILD/out/$top.dspf"
# A local copy of the kit's QRC folder, so options can be patched without
# touching the PDK. PDK_QRC_MERGE_OPTS: options a kit repeats that this
# Quantus wants once, comma-separated (seen: -extract_mos_diffusion_res_by_device).
cp -r "$PDK_QRC_DIR" qrc_tech && chmod -R u+w qrc_tech
for opt in ${PDK_QRC_MERGE_OPTS:-}; do
  python3 "$C2V_FLOW/py/qrc_merge_opt.py" "$opt" qrc_tech/*INIT* || true
done
cat > quantus.cmd <<Q
capacitance -decoupling_factor 1.0 -ground_net "${PDK_GROUND_NET:-VSS}"
extract -selection "all" -type "rc_coupled"
extraction_setup -net_name_space "SCHEMATIC"
filter_cap -exclude_self_cap "true" -exclude_floating_nets "true"
input_db -type pvs -directory_name "../lvs/svdb" -hierarchy_delimiter "/" -run_name "$top"
output_db -type dspf -device_finger_delimiter "@" -busbit_delimiter "<>" \\
    -disable_instances false -hierarchy_delimiter "/" \\
    -include_cap_model "false" -include_parasitic_cap_model "comment" \\
    -include_parasitic_res_model "comment" -include_res_model "false" -sub_node_char "#"
output_setup -directory_name "." -file_name "$top.dspf" -net_name_space "SCHEMATIC" \\
    -temporary_directory_name "qrc_tmp"
process_technology -technology_directory "qrc_tech"
distributed_processing -multi_cpu ${C2V_CPUS:-4}
log_file -file_name "quantus.log"
Q
quantus -cmd quantus.cmd < /dev/null > quantus.out 2>&1 || true
[ -s "$top.dspf" ] || { tail -30 quantus.out; fail "Quantus wrote no DSPF (work/pex/quantus.log)"; }
cp "$top.dspf" "$C2V_BUILD/out/$top.dspf"
info "DSPF: out/$top.dspf"
