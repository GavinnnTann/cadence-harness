# designs/gcd - the example design: an 8-bit greatest-common-divisor unit.
# Sourced on the server by flow/run.sh. Paths are relative to this folder.
DESIGN_TOP=gcd                       # top module (and the design's name everywhere)
DESIGN_TB=tb_gcd                     # testbench top module
DESIGN_RTL="rtl/gcd.v"               # RTL files, in order (globs ok)
DESIGN_TB_FILES="tb/tb_gcd.sv"
DESIGN_SDC="constraints/gcd.sdc"
DESIGN_CLOCK_PORT=clk
# Runs in the simulation folder before every simulation: the golden model
# writes vectors.mem, which the testbench reads.
DESIGN_TB_PREP='python3 "$C2V_DESIGN_DIR/tb/gen_vectors.py"'
DESIGN_UTIL=0.6                      # core utilisation
DESIGN_ASPECT=1.0                    # core height / width
# DESIGN_PINS="pins.io"              # own pin placement (Innovus io file); default: ins left, outs right
# DESIGN_DRC_WAIVE=""                # extra DRC rule regexes to waive, with a reason in a comment
# Transistor level (spectre stage): writes stimulus.json, a cycle table.
DESIGN_SPECTRE_STIM='python3 "$C2V_DESIGN_DIR/spectre/stimulus.py"'
