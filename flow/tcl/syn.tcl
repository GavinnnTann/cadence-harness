# Genus: RTL -> a gate netlist on the PDK's standard cells.
# Reads:  DESIGN_RTL, DESIGN_SDC, DESIGN_INCDIRS (design.sh); PDK_LIB_SYN, PDK_DONT_USE (pdk.sh)
# Writes: out/<top>_syn.{v,sdc,sdf}, rpt/syn_*.rpt
source $env(C2V_FLOW)/tcl/common.tcl

proc c2v_syn_read {} {
    global TOP
    set_db hdl_track_filename_row_col true
    set_db lp_power_unit mW
    set_db init_lib_search_path [list]
    read_libs [c2v_list PDK_LIB_SYN [c2v_env PDK_LIB_SLOW]]
    set inc [c2v_files DESIGN_INCDIRS]
    if {[llength $inc]} { set_db init_hdl_search_path $inc }
    read_hdl -sv [c2v_files DESIGN_RTL]
    elaborate $TOP
    foreach f [c2v_files DESIGN_SDC] { read_sdc $f }
    foreach c [c2v_list PDK_DONT_USE] {
        foreach lc [get_db lib_cells */$c] { set_db $lc .dont_use true }
    }
    # A design whose references don't resolve would map to nothing useful.
    check_design -unresolved > $::RPT/syn_unresolved.rpt
    set n [llength [get_db hinsts -if {.unresolved == true}]]
    if {$n > 0} { error "$n unresolved instances (see rpt/syn_unresolved.rpt)" }
}

proc c2v_syn_map {} {
    set effort [c2v_env DESIGN_SYN_EFFORT medium]
    set_db syn_generic_effort $effort
    set_db syn_map_effort     $effort
    set_db syn_opt_effort     $effort
    syn_generic
    syn_map
    syn_opt
}

proc c2v_syn_write {} {
    global TOP OUT RPT
    report_timing -max_paths 5 > $RPT/syn_timing.rpt
    report_area                > $RPT/syn_area.rpt
    report_gates               > $RPT/syn_gates.rpt
    report_power               > $RPT/syn_power.rpt
    report_qor                 > $RPT/syn_qor.rpt
    check_design -all          > $RPT/syn_check_design.rpt
    write_hdl > $OUT/${TOP}_syn.v
    write_sdc > $OUT/${TOP}_syn.sdc
    write_sdf -timescale ns -nonegchecks -recrem split -edges check_edge \
              -setuphold split > $OUT/${TOP}_syn.sdf
}

c2v_stages {c2v_syn_read c2v_syn_map c2v_syn_write}
c2v_info "syn done"
exit
