# Innovus (stylus): Genus's gates -> a placed, clock-treed, routed and checked
# block, plus every view needed downstream (simulation, Virtuoso, LVS, reuse
# as a macro). Each step is a proc, so a human or an agent can also step
# through it in an interactive Innovus: source this file after `set C2V_STEP 1`.
#
# Reads (site/pdk.sh): PDK_LEF PDK_SITE PDK_ROUTING_LAYERS PDK_CELL_POWER_PINS
#   PDK_CELL_GROUND_PINS PDK_RING_* PDK_STRIPE_* PDK_PIN_LAYER_* PDK_ENDCAP
#   PDK_CTS_* PDK_FILLERS PDK_LVS_PHYS_CELLS PDK_SIGNAL_BOTTOM_LAYER PDK_LEF_VERSION
# Reads (design.sh): DESIGN_UTIL DESIGN_ASPECT DESIGN_CORE_MARGIN DESIGN_PINS
#   DESIGN_CLOCK_PORT DESIGN_PIN_SPACING
# Writes: out/<top>.{def,lef}, out/<top>_pnr{,_pg,_lvs}.v, out/<top>_pnr.sdf,
#   out/<top>_{wc,bc}.lib, rpt/pnr_*, work/pnr/<top>_final (Innovus database)
source $env(C2V_FLOW)/tcl/common.tcl

proc c2v_pnr_import {} {
    global TOP OUT POWER GROUND
    set_db init_power_nets  $POWER
    set_db init_ground_nets $GROUND
    read_mmmc     $::env(C2V_FLOW)/tcl/mmmc.tcl
    read_physical -lef [c2v_list PDK_LEF]
    read_netlist  $OUT/${TOP}_syn.v -top $TOP
    init_design
    # The cells' own supply pin names (vdd!, VDD, VPWR ...) onto the block's nets.
    foreach p [c2v_list PDK_CELL_POWER_PINS $POWER]  { connect_global_net $POWER  -type pg_pin -pin_base_name $p -inst_base_name * }
    foreach p [c2v_list PDK_CELL_GROUND_PINS $GROUND] { connect_global_net $GROUND -type pg_pin -pin_base_name $p -inst_base_name * }
    connect_global_net $POWER  -type tie_hi -inst_base_name *
    connect_global_net $GROUND -type tie_lo -inst_base_name *
}

proc c2v_pnr_floorplan {} {
    global POWER GROUND LAYERS
    set util   [c2v_env DESIGN_UTIL 0.6]
    set aspect [c2v_env DESIGN_ASPECT 1.0]
    set m      [c2v_env DESIGN_CORE_MARGIN [c2v_env PDK_CORE_MARGIN 15]]
    create_floorplan -core_margins_by die -site [c2v_req PDK_SITE] \
                     -core_density_size $aspect $util $m $m $m $m
    c2v_pnr_pins
    # Core ring: horizontal sides on the first ring layer, vertical on the second.
    lassign [c2v_list PDK_RING_LAYERS [lrange $LAYERS 0 1]] lh lv
    set w [c2v_env PDK_RING_WIDTH 3]; set s [c2v_env PDK_RING_SPACING 1]; set o [c2v_env PDK_RING_OFFSET 1]
    add_rings -nets [list $GROUND $POWER] -type core_rings -follow core \
              -layer   [list top $lh bottom $lh left $lv right $lv] \
              -width   [list top $w bottom $w left $w right $w] \
              -spacing [list top $s bottom $s left $s right $s] \
              -offset  [list top $o bottom $o left $o right $o]
    # Vertical stripes, only if the core is wide enough to need them.
    set pitch [c2v_env PDK_STRIPE_PITCH 0]
    if {$pitch > 0} {
        set core_w [expr {[lindex [get_db designs .core_bbox] 0 2] - [lindex [get_db designs .core_bbox] 0 0]}]
        if {$core_w > 2 * $pitch} {
            add_stripes -nets [list $GROUND $POWER] -layer [c2v_env PDK_STRIPE_LAYER $lv] -direction vertical \
                        -width [c2v_env PDK_STRIPE_WIDTH $w] -spacing $s -set_to_set_distance $pitch \
                        -start_offset [expr {$pitch / 2.0}]
        }
    }
    if {[c2v_env PDK_ENDCAP] ne ""} {
        set_db add_endcaps_left_edge  [c2v_env PDK_ENDCAP]
        set_db add_endcaps_right_edge [c2v_env PDK_ENDCAP]
        add_endcaps -prefix ENDCAP
    }
    lassign $LAYERS l1 l2
    route_special -connect {core_pin} -core_pin_target {first_after_row_end} \
                  -allow_jogging 1 -allow_layer_change 1 \
                  -layer_change_range [list ${l1}(1) ${l2}(2)] \
                  -crossover_via_layer_range [list ${l1}(1) ${l2}(2)] \
                  -target_via_layer_range [list ${l1}(1) ${l2}(2)]
}

# Pins: a design's own pins.io file if it has one (Innovus read_io_file
# format), else inputs on the left, outputs on the right, clock and reset on top.
proc c2v_pnr_pins {} {
    global POWER GROUND
    set io [c2v_env DESIGN_PINS]
    if {$io ne ""} { read_io_file [c2v_files DESIGN_PINS]; return }
    set clk [c2v_list DESIGN_CLOCK_PORT]
    set top_pins {}; set ins {}; set outs {}
    foreach p [get_db ports] {
        set n [get_db $p .name]
        if {$n in [list $POWER $GROUND]} continue
        if {$n in $clk || [regexp -nocase {^(rst|reset)} $n]} { lappend top_pins $n; continue }
        if {[get_db $p .direction] eq "out"} { lappend outs $n } else { lappend ins $n }
    }
    set lr [c2v_env PDK_PIN_LAYER_LR [lindex $::LAYERS end]]
    set tb [c2v_env PDK_PIN_LAYER_TB [lindex $::LAYERS 1]]
    set sp [c2v_env DESIGN_PIN_SPACING 2]
    foreach {pins side layer} [list $ins Left $lr $outs Right $lr $top_pins Top $tb] {
        if {[llength $pins]} {
            edit_pin -pin $pins -side $side -layer $layer -spread_type center \
                     -spacing $sp -unit track -fix_overlap 1 -fixed_pin 1
        }
    }
}

proc c2v_pnr_place {} {
    global LAYERS
    set_db design_top_routing_layer    [lindex $LAYERS end]
    set_db design_bottom_routing_layer [lindex $LAYERS 0]
    foreach c [c2v_list PDK_DONT_USE] {
        foreach lc [get_db base_cells $c] { set_db $lc .dont_use true }
    }
    place_opt_design
}

proc c2v_pnr_cts {} {
    global LAYERS
    if {[c2v_env DESIGN_CLOCK_PORT] eq ""} { c2v_info "no DESIGN_CLOCK_PORT: no clock tree"; return }
    if {[c2v_env PDK_CTS_BUFFERS] ne ""}   { set_db cts_buffer_cells   [c2v_list PDK_CTS_BUFFERS] }
    if {[c2v_env PDK_CTS_INVERTERS] ne ""} { set_db cts_inverter_cells [c2v_list PDK_CTS_INVERTERS] }
    # The default route types ask for preferred layers a short metal stack may
    # not have, and come out empty. Name ones it can use.
    lassign [c2v_list PDK_CTS_LAYERS [lrange $LAYERS end-1 end]] bot top
    create_route_type -name c2v_clk -top_preferred_layer $top -bottom_preferred_layer $bot
    set_db cts_route_type_top   c2v_clk
    set_db cts_route_type_trunk c2v_clk
    set_db cts_route_type_leaf  c2v_clk
    create_clock_tree_spec -out_file $::RPT/pnr_ccopt.spec
    ccopt_design
    opt_design -post_cts -hold
}

proc c2v_pnr_route {} {
    # Post-route optimisation analyses crosstalk, which needs OCV timing.
    set_db timing_analysis_type ocv
    set_db route_design_with_timing_driven true
    set_db route_design_with_si_driven [c2v_env PDK_SI_DRIVEN false]
    set bl [c2v_env PDK_SIGNAL_BOTTOM_LAYER]
    if {$bl ne ""} {
        # Prefer (not force) signal wiring above the first metal: long M1
        # runs in sparse rows leave room only for tap-less fillers.
        set_db [get_db nets -if {.is_power == false && .is_ground == false}] .bottom_preferred_layer [get_db layers $bl]
    }
    route_design -global_detail
    set_db extract_rc_engine post_route
    opt_design -post_route -setup -hold
    if {[c2v_env PDK_FILLERS] ne ""} { add_fillers -base_cells [c2v_list PDK_FILLERS] -prefix FILLER }
    route_eco
    check_drc -out_file $::RPT/pnr_drc_pre_fix.rpt
    if {[llength [get_db markers]] > 0} { route_eco -fix_drc }
}

proc c2v_pnr_report {} {
    global RPT
    time_design -post_route       -report_dir $RPT/pnr_timing -report_prefix setup
    time_design -post_route -hold -report_dir $RPT/pnr_timing -report_prefix hold
    report_timing -max_paths 10     > $RPT/pnr_timing.rpt
    report_area                     > $RPT/pnr_area.rpt
    report_power -out_file            $RPT/pnr_power.rpt
    report_gate_count -out_file       $RPT/pnr_gates.rpt
    check_drc          -out_file      $RPT/pnr_drc.rpt
    check_connectivity -type all -out_file $RPT/pnr_connectivity.rpt
    check_process_antenna -out_file   $RPT/pnr_antenna.rpt
    set f [open $RPT/pnr_die.txt w]
    puts $f "die  [get_db designs .bbox]"
    puts $f "core [get_db designs .core_bbox]"
    puts $f "cells [llength [get_db insts -if {.is_physical == false}]]"
    close $f
}

proc c2v_pnr_export {} {
    global TOP OUT
    # Simulation: logic only, delays from the slow corner.
    write_netlist $OUT/${TOP}_pnr.v
    write_sdf $OUT/${TOP}_pnr.sdf -recompute_delay_calc -view wc
    write_netlist $OUT/${TOP}_pnr_pg.v -include_pg_ports
    # Virtuoso schematic for LVS: physical-only cells that hold devices (some
    # kits' fillers carry dummy transistors) must be in it, or LVS fails.
    set phys [c2v_list PDK_LVS_PHYS_CELLS]
    if {[llength $phys]} { write_netlist $OUT/${TOP}_pnr_lvs.v -include_phys_cells $phys } \
    else                 { write_netlist $OUT/${TOP}_pnr_lvs.v }
    write_def -floorplan -netlist -routing $OUT/${TOP}.def
    # Reuse as a hard macro: outline + pins, and timing models (each needs its
    # view active for both setup and hold).
    write_lef_abstract -[c2v_env PDK_LEF_VERSION 5.8] -stripe_pins $OUT/${TOP}.lef
    set_analysis_view -setup {wc bc} -hold {wc bc}
    write_timing_model -view wc $OUT/${TOP}_wc.lib
    write_timing_model -view bc $OUT/${TOP}_bc.lib
    write_db ${TOP}_final
}

if {![info exists C2V_STEP]} {
    c2v_stages {c2v_pnr_import c2v_pnr_floorplan c2v_pnr_place c2v_pnr_cts c2v_pnr_route c2v_pnr_report c2v_pnr_export}
    c2v_info "pnr done"
    exit
}
