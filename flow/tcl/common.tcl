# Shared by every Genus/Innovus script. flow/run.sh exports the site profile
# (site/pdk.sh) and the design's settings (designs/<d>/design.sh) as
# environment variables; these helpers read them.

proc c2v_env {name {default ""}} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default
}

proc c2v_req {name} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    puts "\[ERROR\]: $name is not set (site/pdk.sh or designs/<d>/design.sh)"
    exit 1
}

# A space-separated list from the environment.
proc c2v_list {name {default ""}} { return [regexp -all -inline {\S+} [c2v_env $name $default]] }

# Design-relative paths (globs allowed) -> absolute paths that exist.
proc c2v_files {name} {
    set out {}
    foreach f [c2v_list $name] {
        if {[file pathtype $f] ne "absolute"} { set f [file join $::DESIGN_DIR $f] }
        set g [glob -nocomplain $f]
        if {$g eq ""} { puts "\[ERROR\]: $name: no such file $f"; exit 1 }
        set out [concat $out $g]
    }
    return $out
}

proc c2v_info {msg} { puts "\[INFO\]: $msg" }

# Run a list of stage procs; stop with exit 1 at the first error.
proc c2v_stages {stages} {
    foreach st $stages {
        c2v_info "===== $st ====="
        if {[catch {$st} msg]} {
            puts "\[ERROR\]: $st failed: $msg"
            puts $::errorInfo
            exit 1
        }
    }
}

set TOP        [c2v_req DESIGN_TOP]
set DESIGN_DIR [c2v_req C2V_DESIGN_DIR]
set B          [c2v_req C2V_BUILD]
set OUT        $B/out
set RPT        $B/rpt
set LAYERS     [c2v_list PDK_ROUTING_LAYERS]
set POWER      [c2v_env PDK_POWER_NET VDD]
set GROUND     [c2v_env PDK_GROUND_NET VSS]
