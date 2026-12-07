"""flow/py/c2v_spectre.py: CDL -> Spectre include, stimulus -> testbench,
and the checker on a synthetic psfascii result."""
import json
import os

import c2v_spectre as cs

CDL = """\
* auCdl netlist excerpt
.PARAM
*.GLOBAL VSS
+        VDD
.SUBCKT inv_core in out inh_gnd inh_vdd
MMN1 out in inh_gnd inh_gnd nmos4 W=GT_MN1W L=GT_MN1L m=1
MMP1 out in inh_vdd inh_vdd pmos4 W=GT_MP1W L=GT_MP1L m=1
.ENDS
.SUBCKT top a<1> a<0> y clk
XI1 a<0> y VSS VDD / inv_core GT_MN1W=1u GT_MN1L=350n GT_MP1W=2u GT_MP1L=350n
.ENDS
"""


def test_dut_conversion(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.setenv("PDK_SPECTRE_MODEL_MAP", "nmos4=modn pmos4=modp")
    (tmp_path / "x.cdl").write_text(CDL)
    cs.dut("x.cdl", "top")
    sp = (tmp_path / "dut.sp").read_text()
    assert ".GLOBAL VDD VSS" in sp
    assert " / " not in sp
    assert " modn " in sp and " modp " in sp and "nmos4" not in sp
    assert ".SUBCKT inv_core in out inh_gnd inh_vdd GT_MN1L=1u GT_MN1W=1u GT_MP1L=1u GT_MP1W=1u" in sp
    assert ".PARAM" not in sp
    ports = json.load(open("dut_ports.json"))["ports"]
    assert ports == ["a<1>", "a<0>", "y", "clk"]


def stim(tmp_path):
    (tmp_path / "dut_ports.json").write_text(json.dumps({"top": "top", "ports": ["a<1>", "a<0>", "y", "clk"]}))
    st = {"period_ns": 20, "clock": "clk", "widths": {"a": 2},
          "cycles": [{"in": {"a": 1}, "expect": {"y": 0}}, {"in": {"a": 2}, "expect": {"y": 1}}]}
    (tmp_path / "stimulus.json").write_text(json.dumps(st))


def test_make_testbench(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.setenv("PDK_SUPPLY_VOLTAGE", "3.3")
    stim(tmp_path)
    cs.make("stimulus.json")
    tb = (tmp_path / "tb.scs").read_text()
    assert "XDUT (a_1 a_0 y clk) top" in tb
    assert "V_a_0 (a_0 0) vsource type=pwl" in tb and "V_a_1 (a_1 0) vsource type=pwl" in tb
    ck = json.load(open("checks.json"))
    assert [c["value"] for c in ck["checks"]] == [0, 1]
    assert ck["checks"][1]["t_ns"] < 40


def write_psf(path, t, y):
    os.makedirs(os.path.dirname(path))
    with open(path, "w") as fh:
        fh.write("HEADER\nVALUE\n")
        for ti, yi in zip(t, y):
            fh.write('"time" %g\n"y" %g\n"VSUPPLY:p" -0.001\n' % (ti, yi))
        fh.write("END\n")


def test_check_pass_and_fail(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    stim(tmp_path)
    cs.make("stimulus.json")
    write_psf("tb.raw/tran.tran.tran", [0, 21e-9, 22e-9, 40e-9], [0, 0, 3.3, 3.3])
    assert cs.check() == 0
    res = json.load(open("results.json"))
    assert res["checks"] == 2 and abs(res["power_mw"] - 3.3) < 1e-6
    os.remove("tb.raw/tran.tran.tran")
    os.rmdir("tb.raw")
    write_psf("tb.raw/tran.tran.tran", [0, 40e-9], [0, 0])
    assert cs.check() == 1
