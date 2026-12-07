# designs/__TOP__ - describe it in README.md.
# Sourced on the server by flow/run.sh. Paths are relative to this folder.
DESIGN_TOP=__TOP__                       # top module (and the design's name everywhere)
DESIGN_TB=tb___TOP__                     # testbench top module
DESIGN_RTL="rtl/__TOP__.v"               # RTL files, in order (globs ok)
DESIGN_TB_FILES="tb/tb___TOP__.sv"
DESIGN_SDC="constraints/__TOP__.sdc"
DESIGN_CLOCK_PORT=clk
# Runs in the simulation folder before every simulation: the golden model
# writes vectors.mem, which the testbench reads.
DESIGN_TB_PREP='python3 "$C2V_DESIGN_DIR/tb/gen_vectors.py"'
DESIGN_UTIL=0.6                      # core utilisation
DESIGN_ASPECT=1.0                    # core height / width
# DESIGN_PINS="pins.io"              # own pin placement (Innovus io file); default: ins left, outs right
# DESIGN_DRC_WAIVE=""                # extra DRC rule regexes to waive, with a reason in a comment
