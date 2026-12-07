# Innovus GUI under xvfb-run: pictures of the routed block -> build/img/pnr_*.png
#   pnr_layout     everything (cells, power, routing, pins)
#   pnr_placement  the cells alone (metal hidden)
#   pnr_clock      the clock net highlighted
source $env(C2V_FLOW)/tcl/common.tcl
read_db $B/work/pnr/${TOP}_final
catch { set_layer_preference instanceName -is_visible 0 }
set size [c2v_env C2V_SNAP_PX 1400]

proc snap {name} {
    global B size
    gui_fit
    gui_redraw
    gui_write_picture $B/img/pnr_${name}.png -format png -width $size -height $size
    c2v_info "wrote img/pnr_${name}.png"
}

snap layout
set metals [concat $LAYERS [get_db [get_db layers -if {.type == cut}] .name]]
foreach l $metals { catch { set_layer_preference $l -is_visible 0 } }
snap placement
foreach l $metals { catch { set_layer_preference $l -is_visible 1 } }
foreach c [c2v_list DESIGN_CLOCK_PORT] {
    catch { gui_highlight [get_db nets $c*] -color yellow }
}
snap clock
exit
