"""tools/c2v_wave.py's VCD reader, including vectors dumped bit by bit."""
import re

import c2v_wave

VCD = """$timescale 1ps $end
$scope module tb $end
$var reg 1 ! clk $end
$var reg 8 " a [7:0] $end
$var wire 1 # r [1] $end
$var wire 1 $ r [0] $end
$scope module dut $end
$var wire 1 % deep $end
$upscope $end
$upscope $end
$enddefinitions $end
#0
0!
b00000101 "
0#
1$
#10000
1!
1#
"""


def test_reader(tmp_path):
    p = tmp_path / "w.vcd"
    p.write_text(VCD)
    ts, sigs = c2v_wave.read_vcd(str(p), re.compile("."))
    assert ts == 1e-3
    assert sigs["clk"] == (1, [(0, "0"), (10000, "1")])
    assert sigs["a"] == (8, [(0, "00000101")])
    assert sigs["r"][0] == 2 and sigs["r"][1][-1] == (10000, "11")
    assert sigs["dut.deep"][0] == 1
