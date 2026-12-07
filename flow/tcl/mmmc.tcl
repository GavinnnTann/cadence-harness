# Innovus MMMC: two views - wc (slow libraries, for setup) and bc (fast
# libraries, for hold) - over one RC corner. Read by pnr.tcl (read_mmmc).
# Reads: PDK_LIB_SLOW, PDK_LIB_FAST, PDK_QRC_TECH or PDK_CAP_TABLE
source $env(C2V_FLOW)/tcl/common.tcl

create_library_set -name slow_libs -timing [c2v_list PDK_LIB_SLOW]
create_library_set -name fast_libs -timing [c2v_list PDK_LIB_FAST [c2v_env PDK_LIB_SLOW]]
create_timing_condition -name tc_slow -library_sets slow_libs
create_timing_condition -name tc_fast -library_sets fast_libs

set rc_args [list -name rc_typ]
if {[c2v_env PDK_QRC_TECH] ne ""} {
    lappend rc_args -qrc_tech [c2v_env PDK_QRC_TECH]
} elseif {[c2v_env PDK_CAP_TABLE] ne ""} {
    lappend rc_args -cap_table [c2v_env PDK_CAP_TABLE]
}
create_rc_corner {*}$rc_args

create_delay_corner -name dc_slow -timing_condition tc_slow -rc_corner rc_typ
create_delay_corner -name dc_fast -timing_condition tc_fast -rc_corner rc_typ
create_constraint_mode -name func -sdc_files [list $OUT/${TOP}_syn.sdc]
create_analysis_view -name wc -constraint_mode func -delay_corner dc_slow
create_analysis_view -name bc -constraint_mode func -delay_corner dc_fast
set_analysis_view -setup wc -hold bc
