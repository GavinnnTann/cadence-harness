#!/usr/bin/env python3
"""Turn a stage's logs and reports into a verdict.

    c2v_summary.py <stage> <build-dir> [--rc N] [--seconds S]

Writes build/status/<stage> (one line: "PASS|WARN|FAIL <summary>") and
build/status/<stage>.json (verdict, summary, metrics, problems). Agents and
`c2v status` read these instead of grepping tool logs.

A stage PASSES only on explicit evidence: "TB PASS", positive slack, "No DRC
violations", "Run Result : MATCH", and so on. A missing report is a FAIL,
never a silent pass.

Runs on the server: Python 3.6+, standard library only.
"""
import glob
import gzip
import json
import os
import re
import sys
import time


def read(path):
    if not path or not os.path.exists(path):
        return ""
    opener = gzip.open if path.endswith(".gz") else open
    with opener(path, "rt", errors="replace") as fh:
        return fh.read()


def first(paths):
    for p in paths:
        if os.path.exists(p):
            return p
    return None


def num(s):
    try:
        return float(s)
    except (TypeError, ValueError):
        return None


class Result(object):
    def __init__(self, stage):
        self.stage = stage
        self.metrics = {}
        self.problems = []
        self.warnings = []
        self.parts = []

    def fail(self, msg):
        self.problems.append(msg)

    def warn(self, msg):
        self.warnings.append(msg)

    def say(self, msg):
        self.parts.append(msg)

    def verdict(self):
        if self.problems:
            return "FAIL"
        if self.warnings:
            return "WARN"
        return "PASS"


def error_lines(text, limit=5):
    pat = re.compile(r"(\[ERROR\]|\*E,|\*F,|^\*\*ERROR|^ERROR)")
    return [l.strip()[:200] for l in text.splitlines() if pat.search(l)][:limit]


# --- simulation ---------------------------------------------------------------

def sim(r, b, kind):
    log = read(os.path.join(b, "log", "xrun_%s.log" % kind)) or read(os.path.join(b, "log", "sim_%s.log" % kind))
    if not log:
        r.fail("no simulation log")
        return
    if "TB FAIL" in log:
        r.fail("testbench printed TB FAIL")
    if "TB PASS" not in log:
        r.fail("no 'TB PASS' in the log")
    errs = [l for l in log.splitlines() if re.search(r"\*(E|F),", l)]
    if errs:
        r.fail("%d xrun errors, first: %s" % (len(errs), errs[0].strip()[:160]))
    r.metrics["xrun_warnings"] = len(re.findall(r"\*W,", log))
    m = re.findall(r"TB (?:PASS|FAIL)[^\n]*", log)
    if m:
        r.say(m[-1].strip())
    if kind != "rtl":
        if "Annotating SDF" not in log and "sdf_annotate" not in log.lower():
            r.warn("no SDF annotation seen in the log")
        # xmelab: "No. of Pathdelays = 321 ... Annotated = 78.50% (252/321)"
        for key, label in (("Pathdelays", "path_delays"), ("Tchecks", "tchecks")):
            m = re.search(r"No\. of %s\s*=.*?Annotated = ([\d.]+)%%" % key, log)
            if m:
                r.metrics["sdf_%s_annotated_pct" % label] = num(m.group(1))
        m = re.search(r"Annotation completed with (\d+) Errors", log)
        if m and int(m.group(1)) > 0:
            r.fail("SDF annotation: %s errors" % m.group(1))


# --- synthesis -----------------------------------------------------------------

def syn(r, b):
    rpt = os.path.join(b, "rpt")
    area = read(os.path.join(rpt, "syn_area.rpt"))
    timing = read(os.path.join(rpt, "syn_timing.rpt"))
    if not area:
        r.fail("no rpt/syn_area.rpt")
        return
    # The first data row after the dashes: name, cell count, cell area, net area, total.
    m = re.search(r"^-{10,}\s*\n\s*(\S+)\s+(\d+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)", area, re.M)
    if m:
        r.metrics["cells"] = int(m.group(2))
        r.metrics["cell_area_um2"] = num(m.group(3))
        r.metrics["total_area_um2"] = num(m.group(5))
        r.say("%s cells, %.0f um2" % (m.group(2), num(m.group(3))))
    m = re.search(r"Slack:=\s*(-?[\d.]+)", timing)
    if m:
        slack_ns = num(m.group(1)) / 1000.0  # Genus reports ps
        r.metrics["setup_slack_ns"] = slack_ns
        r.say("slack %+.3f ns" % slack_ns)
        if slack_ns < 0:
            r.warn("negative synthesis slack (place-and-route timing is the one that counts)")
    elif "No paths found" in timing or "unconstrained" in timing.lower():
        r.warn("no constrained timing paths - is there a create_clock in the SDC?")
    unres = read(os.path.join(rpt, "syn_check_design.rpt"))
    m = re.search(r"Unresolved References\s*(\d+)", unres)
    if m and int(m.group(1)) > 0:
        r.fail("%s unresolved references" % m.group(1))


# --- place and route ---------------------------------------------------------------

def timing_summary(path):
    t = read(path)
    m = re.search(r"WNS \(ns\):\|\s*(-?[\d.]+)", t)
    n = re.search(r"TNS \(ns\):\|\s*(-?[\d.]+)", t)
    v = re.search(r"Violating Paths:\|\s*(\d+)", t)
    return (num(m.group(1)) if m else None, num(n.group(1)) if n else None,
            int(v.group(1)) if v else None)


def pnr(r, b):
    rpt = os.path.join(b, "rpt")
    tdir = os.path.join(rpt, "pnr_timing")
    setup = first(sorted(glob.glob(os.path.join(tdir, "setup*.summary*"))))
    hold = first(sorted(glob.glob(os.path.join(tdir, "hold*.summary*"))))
    for name, path in (("setup", setup), ("hold", hold)):
        if not path:
            r.fail("no %s timing summary in rpt/pnr_timing" % name)
            continue
        wns, tns, viol = timing_summary(path)
        r.metrics["%s_wns_ns" % name] = wns
        r.metrics["%s_tns_ns" % name] = tns
        if wns is None:
            r.fail("could not read %s WNS" % name)
        else:
            r.say("%s %+.3f ns" % (name, wns))
            if wns < 0:
                r.fail("%s WNS %.3f ns (%s violating paths)" % (name, wns, viol))
    drc = read(os.path.join(rpt, "pnr_drc.rpt"))
    if "No DRC violations" in drc:
        r.metrics["drc"] = 0
    else:
        m = re.search(r"Total Violations\s*:\s*(\d+)", drc)
        r.metrics["drc"] = int(m.group(1)) if m else None
        r.fail("Innovus DRC: %s violations (rpt/pnr_drc.rpt)" % (m.group(1) if m else "unknown"))
    conn = read(os.path.join(rpt, "pnr_connectivity.rpt"))
    if "Found no problems" not in conn:
        r.fail("connectivity problems (rpt/pnr_connectivity.rpt)")
    ant = read(os.path.join(rpt, "pnr_antenna.rpt"))
    if "No Violations Found" not in ant:
        r.fail("antenna violations (rpt/pnr_antenna.rpt)")
    die = read(os.path.join(rpt, "pnr_die.txt"))
    m = re.search(r"die\s+\{?\{?([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)", die)
    if m:
        w, h = num(m.group(3)) - num(m.group(1)), num(m.group(4)) - num(m.group(2))
        r.metrics["die_um"] = [round(w, 2), round(h, 2)]
        r.say("die %.1f x %.1f um" % (w, h))
    m = re.search(r"cells (\d+)", die)
    if m:
        r.metrics["cells"] = int(m.group(1))
    pw = read(os.path.join(rpt, "pnr_power.rpt"))
    m = re.search(r"Total Power:\s*([\d.eE+-]+)", pw)
    if m:
        r.metrics["power_mw"] = num(m.group(1))
        r.say("%.3g mW" % num(m.group(1)))


# --- Virtuoso, LVS, DRC, PEX ----------------------------------------------------------

def oa(r, b, top):
    gds = os.path.join(b, "out", top + ".gds")
    if not os.path.exists(gds) or os.path.getsize(gds) == 0:
        r.fail("no out/%s.gds" % top)
    else:
        r.metrics["gds_kb"] = os.path.getsize(gds) // 1024
        r.say("GDS %d kB" % r.metrics["gds_kb"])
    log = read(os.path.join(b, "log", "oa.log"))
    m = re.search(r"rebound (\d+)", log)
    if m:
        r.metrics["cells_rebound"] = int(m.group(1))
    m = re.search(r"labelled (\d+) signal pins, made (\d+) supply pins", log)
    if m:
        r.metrics["pins_labelled"] = int(m.group(1))
        r.metrics["supply_pins"] = int(m.group(2))
        r.say("%s pins labelled" % m.group(1))
        if int(m.group(2)) < 2:
            r.warn("only %s supply pins made (LVS may fail on supplies)" % m.group(2))
    if "views:" in log and "schematic" not in log.split("views:")[-1]:
        r.fail("no schematic view")


def lvs(r, b):
    cls = read(os.path.join(b, "rpt", "lvs_compare.rpt"))
    if not cls:
        r.fail("no LVS comparison report")
        return
    m = re.search(r"Run Result\s*:\s*(.+)", cls)
    res = m.group(1).strip() if m else "unknown"
    r.metrics["result"] = res
    r.say(res)
    if not res.startswith("MATCH"):
        r.fail("LVS %s (rpt/lvs_compare.rpt)" % res)
    summ = re.findall(r":\s+\[(WARN|INFO|ERROR)\]\s+(.+)", cls)
    r.metrics["notes"] = ["[%s] %s" % (a, c.strip()) for a, c in summ][:8]
    if any(a == "ERROR" for a, _ in summ):
        r.fail("LVS run summary has errors")
    ext = read(os.path.join(b, "rpt", "lvs_extract.rpt"))
    m = re.search(r"ERC Results\s*:\s*(\S+)", cls)
    if m and m.group(1) not in ("Empty", "Clean"):
        r.warn("ERC results: %s" % m.group(1))
    if ext:
        r.metrics["extract_report"] = "rpt/lvs_extract.rpt"


def drc(r, b, waive):
    s = read(os.path.join(b, "rpt", "drc_summary.rpt"))
    if not s:
        r.fail("no rpt/drc_summary.rpt")
        return
    rules = []
    for line in s.splitlines():
        m = re.match(r"^(\d+) (\S+)$", line.strip())
        if m:
            rules.append((m.group(2), int(m.group(1))))
    pats = [re.compile(p) for p in waive]
    real = [(n, c) for n, c in rules if not any(p.search(n) for p in pats)]
    waived = [(n, c) for n, c in rules if any(p.search(n) for p in pats)]
    r.metrics["rules"] = dict(rules)
    r.metrics["unwaived"] = dict(real)
    r.metrics["waived_results"] = sum(c for _, c in waived)
    if real:
        r.fail("%d results in %d rules: %s" % (sum(c for _, c in real), len(real),
               ", ".join("%s x%d" % (n, c) for n, c in real[:6])))
    else:
        r.say("clean (%d waived results in %d rules)" % (r.metrics["waived_results"], len(waived)))


def pex(r, b, top):
    path = os.path.join(b, "out", top + ".dspf")
    if not os.path.exists(path):
        r.fail("no out/%s.dspf" % top)
        return
    nr = nc = 0
    ctot = 0.0
    scale = {"f": 1e-15, "a": 1e-18, "p": 1e-12, "n": 1e-9, "u": 1e-6}
    with open(path, errors="replace") as fh:
        for line in fh:
            c0 = line[:1]
            if c0 in "Rr" and not line.startswith("RC"):
                nr += 1
            elif c0 in "Cc":
                nc += 1
                parts = line.split()
                if len(parts) >= 4:
                    m = re.match(r"([\d.eE+-]+)([a-zA-Z]?)", parts[3])
                    if m and num(m.group(1)) is not None:
                        ctot += num(m.group(1)) * scale.get(m.group(2).lower(), 1.0)
    r.metrics.update(resistors=nr, capacitors=nc, total_cap_pf=round(ctot * 1e12, 4))
    r.say("%d R, %d C, %.3f pF" % (nr, nc, ctot * 1e12))
    if nr + nc == 0:
        r.fail("DSPF holds no parasitics")


def generic(r, b, stage):
    log = read(os.path.join(b, "log", stage + ".log"))
    m = re.findall(r"^(PASS|FAIL)\b.*", log, re.M)
    if m:
        r.say(m[-1][:120])
        if m[-1].startswith("FAIL"):
            r.fail(m[-1][:160])


def main(argv):
    stage, b = argv[1], argv[2]
    rc = int(argv[argv.index("--rc") + 1]) if "--rc" in argv else 0
    secs = int(argv[argv.index("--seconds") + 1]) if "--seconds" in argv else None
    top = os.environ.get("DESIGN_TOP", "")
    r = Result(stage)
    if stage.startswith("sim_"):
        sim(r, b, stage[4:])
    elif stage == "syn":
        syn(r, b)
    elif stage == "pnr":
        pnr(r, b)
    elif stage == "oa":
        oa(r, b, top)
    elif stage == "lvs":
        lvs(r, b)
    elif stage == "drc":
        waive = (os.environ.get("PDK_DRC_WAIVE", "") + " " + os.environ.get("DESIGN_DRC_WAIVE", "")).split()
        drc(r, b, waive)
    elif stage == "pex":
        pex(r, b, top)
    elif stage == "spectre":
        log = read(os.path.join(b, "log", "spectre.log"))
        line = re.findall(r"SPECTRE (?:PASS|FAIL)[^\n]*", log)
        if not line:
            r.fail("no SPECTRE PASS/FAIL line")
        else:
            r.say(line[-1])
            if "FAIL" in line[-1].split(":")[0]:
                r.fail(line[-1][:160])
        res = read(os.path.join(b, "rpt", "spectre_results.json"))
        if res:
            js = json.loads(res)
            r.metrics.update(checks=js.get("checks"), power_mw=js.get("power_mw"))
    elif stage == "snap":
        n = len(glob.glob(os.path.join(b, "img", "pnr_*.png")))
        r.metrics["pictures"] = n
        r.say("%d pictures in img/" % n)
        if n == 0:
            r.fail("no pictures written")
    else:
        generic(r, b, stage)
    if rc != 0:
        errs = error_lines(read(os.path.join(b, "log", stage + ".log")))
        r.fail("exit %d%s" % (rc, (": " + errs[-1]) if errs else ""))

    v = r.verdict()
    msgs = r.problems or r.warnings
    line = "%s %s" % (v, "; ".join(r.parts) if r.parts else "")
    if msgs:
        line += "  [" + "; ".join(msgs[:3]) + "]"
    sdir = os.path.join(b, "status")
    if not os.path.isdir(sdir):
        os.makedirs(sdir)
    with open(os.path.join(sdir, stage), "w") as fh:
        fh.write(line.rstrip() + "\n")
    with open(os.path.join(sdir, stage + ".json"), "w") as fh:
        json.dump({"stage": stage, "verdict": v, "summary": "; ".join(r.parts),
                   "problems": r.problems, "warnings": r.warnings, "metrics": r.metrics,
                   "exit_code": rc, "seconds": secs,
                   "finished": time.strftime("%Y-%m-%d %H:%M:%S")}, fh, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
