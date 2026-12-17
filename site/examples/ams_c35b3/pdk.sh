# PDK profile: ams AG C35B3C0 (0.35 um CMOS, 3 metals, 3.3 V) with the
# hitkit 4.10 CORELIB standard cells - the kit cadence-harness was first built
# and tested on. Paths are relative to $AMS_DIR, which the kit's own login
# setup exports. Copy to site/pdk.sh and site/hooks/oa_init.sh.
# Contains only file locations and cell/layer names; nothing from the kit itself.

K=$AMS_DIR
PDK_LIB_SYN="$K/liberty/c35_3.3V/c35_CORELIB_TYP.lib"
PDK_LIB_SLOW="$K/liberty/c35_3.3V/c35_CORELIB_WC.lib"
PDK_LIB_FAST="$K/liberty/c35_3.3V/c35_CORELIB_BC.lib"
PDK_LEF="$K/cds/HK_C35/LEF/c35b3/c35b3.lef $K/cds/HK_C35/LEF/c35b3/CORELIB.lef"
PDK_QRC_TECH="$K/pvs/c35b3/c35b3/QRC-typical/qrcTechFile"
PDK_VERILOG="$K/verilog/c35b3/c35_CORELIB.v $K/verilog/udp.v"

PDK_SITE=standard
PDK_ROUTING_LAYERS="MET1 MET2 MET3"
PDK_POWER_NET=VDD
PDK_GROUND_NET=VSS
PDK_CELL_POWER_PINS="vdd!"
PDK_CELL_GROUND_PINS="gnd!"
PDK_CORE_MARGIN=14
PDK_RING_LAYERS="MET1 MET2"
PDK_RING_WIDTH=3
PDK_RING_SPACING=0.6
PDK_RING_OFFSET=0.6
PDK_PIN_LAYER_LR=MET3
PDK_PIN_LAYER_TB=MET2
PDK_ENDCAP=ENDCAP
PDK_CTS_BUFFERS="CLKBU2 CLKBU4 CLKBU6 CLKBU8"
PDK_CTS_INVERTERS="CLKIN1 CLKIN2 CLKIN3 CLKIN4 CLKIN6 CLKIN8"
PDK_CTS_LAYERS="MET2 MET3"
# FILLANT* carry antenna diodes that stay unconnected (floating-net ERC) and
# FILLRT* hold resistors, so only the plain fillers. FILL2..FILL25 contain
# dummy transistors, so they must be in the LVS netlist too.
PDK_FILLERS="FILL25 FILL10 FILL5 FILL2 FILL1"
PDK_LVS_PHYS_CELLS="FILL25 FILL10 FILL5 FILL2"

H=$K/cds/HK_C35
PDK_CDS_LIB="$K/cds/HK_ALL/env/cds.lib"
PDK_OA_LIBS="TECH_C35B3=$H/TECH_C35B3 PRIMLIB=$H/PRIMLIB CORELIB=$H/CORELIB IOLIB_3M=$H/IOLIB_3M ESDLIB=$H/ESDLIB GATES=$H/GATES"
PDK_TECH_LIB=TECH_C35B3
PDK_CELL_LIB=CORELIB
PDK_LAYERMAP="$H/TECH_C35B3/TECH_C35B3.layermap"
PDK_PIN_LABELS="MET1:PIN:metal1 MET2:PIN:metal2 MET3:PIN:metal3"
PDK_SUPPLY_PIN_LAYER=MET2
PDK_PIN_LABEL_HEIGHT=0.6

PDK_CDL_VIEWS="auCdl cmos_sch schematic"
PDK_LVS_RENAME="vdd!=VDD gnd!=VSS"
PDK_LVS_DECK="$K/pvs/c35b3/c35b3c0/lvs.pvl"
PDK_DRC_DECK="$K/pvs/c35b3/c35b3c0/drc.pvl"
# A block on its own trips the deck's whole-die checks (metal density, top
# metal blocks); those belong to the chip. INFO_* results are information.
PDK_DRC_WAIVE="^INFO_ _REC$ _DIE_RATIO_ MET3BLOCK"
PDK_QRC_DIR="$K/pvs/c35b3/c35b3/QRC-typical"
PDK_QRC_MERGE_OPTS="-extract_mos_diffusion_res_by_device"

PDK_SPECTRE_INCLUDES="$K/spectre/c35/process.scs|$K/spectre/c35/processOption/C35B3C0.scs|$K/spectre/c35/cmos53.scs section=cmostm"
PDK_SUPPLY_VOLTAGE=3.3
# LVS and Quantus name the transistors nmos4/pmos4; the Spectre models are
# modn/modp. The n-well diodes (p_nwd) are reverse-biased: left out.
PDK_SPECTRE_MODEL_MAP="nmos4=modn pmos4=modp"
PDK_SPECTRE_DROP_MODELS="p_nwd"
unset K H
