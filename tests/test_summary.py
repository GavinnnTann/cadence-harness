"""flow/py/c2v_summary.py on real (scrubbed) reports from a gcd run, and on
the same reports broken in the ways that matter."""
import re

from conftest import verdict

WAIVE = {"PDK_DRC_WAIVE": "^INFO_ _REC$ _DIE_RATIO_ MET3BLOCK"}


def edit(path, old, new):
    s = path.read_text()
    assert old in s, old
    path.write_text(s.replace(old, new))


def test_all_stages_pass_on_real_reports(build):
    for stage in ["sim_rtl", "syn", "sim_pnr", "pnr", "oa", "lvs", "pex"]:
        js, line = verdict(build, stage)
        assert js["verdict"] == "PASS", (stage, js)
        assert line.startswith("PASS")
    js, _ = verdict(build, "drc", env=WAIVE)
    assert js["verdict"] == "PASS" and js["metrics"]["waived_results"] == 14


def test_numbers_are_read(build):
    syn, _ = verdict(build, "syn")
    assert syn["metrics"]["cells"] == 94
    assert abs(syn["metrics"]["setup_slack_ns"] - 14.166) < 1e-6
    pnr, _ = verdict(build, "pnr")
    assert pnr["metrics"]["setup_wns_ns"] == 9.304
    assert pnr["metrics"]["hold_wns_ns"] == 0.295
    assert pnr["metrics"]["die_um"] == [196.0, 171.6]
    sim, _ = verdict(build, "sim_pnr")
    assert sim["metrics"]["sdf_tchecks_annotated_pct"] == 29.32
    lvs, _ = verdict(build, "lvs")
    assert lvs["metrics"]["result"] == "MATCH"
    pex, _ = verdict(build, "pex")
    assert pex["metrics"]["resistors"] == 20 and pex["metrics"]["capacitors"] == 20


def test_tb_fail_is_fail(build):
    edit(build / "log" / "xrun_rtl.log", "TB PASS: 200 vectors", "TB FAIL: 3 of 200 vectors wrong")
    js, _ = verdict(build, "sim_rtl")
    assert js["verdict"] == "FAIL"


def test_missing_tb_pass_is_fail(build):
    edit(build / "log" / "xrun_rtl.log", "TB PASS: 200 vectors", "")
    js, _ = verdict(build, "sim_rtl")
    assert js["verdict"] == "FAIL"


def test_negative_setup_slack_fails_pnr(build):
    p = build / "rpt" / "pnr_timing" / "setup.summary"
    s = p.read_text()
    p.write_text(re.sub(r"WNS \(ns\):\|\s*[\d.]+", "WNS (ns):| -0.512", s, count=1))
    js, _ = verdict(build, "pnr")
    assert js["verdict"] == "FAIL" and any("setup" in x for x in js["problems"])


def test_innovus_drc_violations_fail_pnr(build):
    (build / "rpt" / "pnr_drc.rpt").write_text("Total Violations : 7 Viols.\n")
    js, _ = verdict(build, "pnr")
    assert js["verdict"] == "FAIL"


def test_lvs_mismatch_fails(build):
    edit(build / "rpt" / "lvs_compare.rpt", "MATCH", "MISMATCH")
    js, _ = verdict(build, "lvs")
    assert js["verdict"] == "FAIL"


def test_unwaived_drc_fails(build):
    js, _ = verdict(build, "drc", env={})
    assert js["verdict"] == "FAIL"
    p = build / "rpt" / "drc_summary.rpt"
    p.write_text(p.read_text() + "3 POLY_SPACING_X\n")
    js, _ = verdict(build, "drc", env=WAIVE)
    assert js["verdict"] == "FAIL" and js["metrics"]["unwaived"] == {"POLY_SPACING_X": 3}


def test_nonzero_exit_is_fail(build):
    js, _ = verdict(build, "syn", rc=1)
    assert js["verdict"] == "FAIL"


def test_missing_reports_fail_not_pass(tmp_path):
    for stage in ["syn", "pnr", "lvs", "drc", "pex", "oa", "sim_rtl"]:
        js, _ = verdict(tmp_path, stage)
        assert js["verdict"] == "FAIL", stage
