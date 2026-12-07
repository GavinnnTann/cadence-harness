#!/usr/bin/env python3
"""designs/<d>/build/status/*.json (from `c2v pull <d>`) -> designs/<d>/build/REPORT.md

    python tools/c2v_report.py <design>

A table of every stage that ran (verdict, time, the numbers that matter),
then the problems and warnings, then the pictures. Standard library only.
"""
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORDER = ["sim_rtl", "syn", "sim_syn", "pnr", "sim_pnr", "snap", "oa", "lvs", "drc", "pex", "spectre"]
PICS = [
    ("pnr_layout.png", "Innovus: the routed block (cell outlines, power ring, routing, pins)"),
    ("pnr_placement.png", "Innovus: placement only"),
    ("pnr_clock.png", "Innovus: the clock net"),
    ("oa_layout.png", "Virtuoso: transistor-level layout (kit IP - do not publish)"),
    ("oa_layout_zoom.png", "Virtuoso: a corner, close up (kit IP - do not publish)"),
    ("gds_preview.png", "KLayout preview of the GDS (kit IP - do not publish)"),
]


def fmt(v):
    if isinstance(v, float):
        return "%.4g" % v
    if isinstance(v, list):
        return " x ".join(fmt(x) for x in v)
    if isinstance(v, dict):
        return ", ".join("%s %s" % (k, fmt(x)) for k, x in list(v.items())[:6]) or "-"
    return str(v)


def load(design):
    b = os.path.join(ROOT, "designs", design, "build")
    st = {}
    for f in glob.glob(os.path.join(b, "status", "*.json")):
        with open(f) as fh:
            js = json.load(fh)
        st[js["stage"]] = js
    return b, st


def render(design, b, st):
    out = ["# %s: build report" % design, ""]
    if not st:
        out.append("No results yet. Run `bin/c2v run %s all`, then `bin/c2v pull %s`." % (design, design))
        return "\n".join(out) + "\n"
    stale = {}
    for s in ORDER:
        p = os.path.join(b, "status", s)
        if os.path.exists(p):
            with open(p) as fh:
                stale[s] = fh.readline().startswith("STALE")
    out += ["| Stage | Verdict | Time | Summary |", "|---|---|---|---|"]
    for s in ORDER:
        if s in st:
            js = st[s]
            v = js["verdict"] + (" (stale)" if stale.get(s) else "")
            t = "%ds" % js["seconds"] if js.get("seconds") is not None else ""
            out.append("| %s | %s | %s | %s |" % (s, v, t, js.get("summary", "").replace("|", "/")))
    out.append("")
    issues = [(s, "problem", p) for s in ORDER if s in st for p in st[s].get("problems", [])]
    issues += [(s, "warning", w) for s in ORDER if s in st for w in st[s].get("warnings", [])]
    if issues:
        out += ["## Problems and warnings", ""]
        out += ["- **%s** (%s): %s" % (s, k, m) for s, k, m in issues]
        out.append("")
    out += ["## Numbers", ""]
    for s in ORDER:
        m = st.get(s, {}).get("metrics", {})
        if m:
            out.append("- **%s**: " % s + "; ".join("%s = %s" % (k, fmt(v)) for k, v in sorted(m.items())))
    out.append("")
    pics = [(f, cap) for f, cap in PICS if os.path.exists(os.path.join(b, "img", f))]
    pics += [(os.path.basename(f), "waveform") for f in sorted(glob.glob(os.path.join(b, "img", "wave_*.png")))]
    if pics:
        out += ["## Pictures", ""]
        for f, cap in pics:
            out += ["**%s**" % cap, "", "![%s](img/%s)" % (cap, f), ""]
    out += ["---", "Simulation and sign-off checks only: nothing here has been fabricated."]
    return "\n".join(out) + "\n"


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    design = sys.argv[1]
    b, st = load(design)
    text = render(design, b, st)
    os.makedirs(b, exist_ok=True)
    path = os.path.join(b, "REPORT.md")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)
    print("wrote " + os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
