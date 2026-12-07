#!/usr/bin/env python3
"""A testbench VCD (from `c2v pull <d> --wave`) -> a PNG of chosen signals.

    python tools/c2v_wave.py <design> [rtl|syn|pnr] [--signals REGEX] [--from NS] [--to NS]

Writes designs/<d>/build/img/wave_<kind>.png. Buses are drawn as boxes with
their decimal value, single bits as lines; X/Z in red. A small VCD reader is built in. Needs matplotlib.
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read_vcd(path, keep):
    """-> (timescale_ns, {name: (width, [(t, value)])}) for the signals in
    the top two scopes whose name matches `keep`. Vectors that the simulator
    dumped bit by bit ("result [7]" ... "result [0]") are put back together."""
    codes = {}      # code -> list of (name, bit index or None)
    sigs, bitval, scope, t = {}, {}, [], 0
    ts_ns = 1.0
    with open(path, errors="replace") as fh:
        header, pending = True, ""
        for line in fh:
            if header:
                pending += line
                if "$end" not in line:
                    continue
                tok, pending = pending.split(), ""
                if not tok:
                    continue
                if tok[0] == "$timescale":
                    m = re.match(r"(\d+)\s*([munpf]?s)", " ".join(tok[1:-1]))
                    if m:
                        ts_ns = int(m.group(1)) * {"s": 1e9, "ms": 1e6, "us": 1e3, "ns": 1.0,
                                                   "ps": 1e-3, "fs": 1e-6}[m.group(2)]
                elif tok[0] == "$scope":
                    scope.append(tok[2])
                elif tok[0] == "$upscope":
                    scope.pop()
                elif tok[0] == "$var" and tok[1] != "parameter":
                    width, code, name = int(tok[2]), tok[3], tok[4]
                    idx = None
                    m = re.match(r"^\[(\d+)\]$", tok[5]) if len(tok) > 6 else None
                    if m and width == 1:
                        idx = int(m.group(1))
                    full = ".".join(scope[1:] + [name])
                    if len(scope) > 2 or not keep.search(full):
                        continue
                    codes.setdefault(code, []).append((full, idx))
                    if idx is None:
                        sigs[full] = (width, [])
                    else:
                        w = max(sigs.get(full, (0, []))[0], idx + 1)
                        sigs[full] = (w, sigs.get(full, (0, []))[1])
                        bitval.setdefault(full, {})[idx] = "x"
                elif tok[0] == "$enddefinitions":
                    header = False
                continue
            s = line.strip()
            if not s:
                continue
            c = s[0]
            if c == "#":
                t = int(s[1:])
                continue
            if c in "bB":
                v, code = s[1:].split()
            elif c in "01xzXZ":
                v, code = c, s[1:]
            else:
                continue
            for name, idx in codes.get(code, ()):
                if idx is None:
                    sigs[name][1].append((t, v.lower()))
                else:
                    bitval[name][idx] = v.lower()
                    w = sigs[name][0]
                    word = "".join(bitval[name].get(i, "x") for i in range(w - 1, -1, -1))
                    ch = sigs[name][1]
                    if ch and ch[-1][0] == t:
                        ch[-1] = (t, word)
                    else:
                        ch.append((t, word))
    return ts_ns, sigs


def plot(sigs, ts_ns, t0, t1, out):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    names = [n for n in sigs if sigs[n][1]]
    if not names:
        sys.exit("no matching signals with changes")
    start = t0 if t0 is not None else 0.0
    end = t1
    fig, ax = plt.subplots(figsize=(14, 0.5 * len(names) + 1))
    for i, n in enumerate(reversed(names)):
        width, ch = sigs[n]
        y = i
        pts = [(tt * ts_ns, v) for tt, v in ch]
        last = None
        for j, (tt, v) in enumerate(pts):
            tn = pts[j + 1][0] if j + 1 < len(pts) else end
            a, b = max(tt, start), min(tn, end)
            if b <= a:
                continue
            if width == 1:
                lvl = {"1": 0.75, "0": 0.15}.get(v, 0.45)
                col = "#1f6f8b" if v in "01" else "#c0392b"
                ax.plot([a, b], [y + lvl, y + lvl], color=col, lw=1.2)
                if last is not None and last != lvl:
                    ax.plot([a, a], [y + last, y + lvl], color=col, lw=1.2)
                last = lvl
            else:
                bad = "x" in v or "z" in v
                ax.add_patch(plt.Rectangle((a, y + 0.15), b - a, 0.6, fill=bad, alpha=0.3 if bad else 1,
                                           fc="#c0392b", ec="#1f6f8b", lw=0.8))
                if not bad and b - a > (end - start) / 80:
                    ax.text((a + b) / 2, y + 0.45, "%d" % int(v, 2), ha="center", va="center", fontsize=6)
    ax.set_yticks([i + 0.45 for i in range(len(names))])
    ax.set_yticklabels(list(reversed(names)), fontsize=8)
    ax.set_ylim(-0.2, len(names))
    ax.set_xlim(start, end)
    ax.set_xlabel("time (ns)")
    ax.grid(axis="x", alpha=0.3)
    fig.tight_layout()
    fig.savefig(out, dpi=130)
    print("wrote " + os.path.relpath(out, ROOT))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("kind", nargs="?", default="rtl", choices=["rtl", "syn", "pnr"])
    ap.add_argument("--signals", default=".", help=r"regex on names in the dumped scope, e.g. 'dut\.(clk|done_o)'")
    ap.add_argument("--from", dest="t0", type=float, help="start, ns")
    ap.add_argument("--to", dest="t1", type=float, help="end, ns (default: first 2000 ns)")
    a = ap.parse_args()
    b = os.path.join(ROOT, "designs", a.design, "build")
    vcd = os.path.join(b, "wave", a.kind + ".vcd")
    if not os.path.exists(vcd):
        sys.exit("no %s - run: bin/c2v pull %s --wave" % (os.path.relpath(vcd, ROOT), a.design))
    ts, sigs = read_vcd(vcd, re.compile(a.signals))
    t1 = a.t1 if a.t1 is not None else (a.t0 or 0) + 2000
    os.makedirs(os.path.join(b, "img"), exist_ok=True)
    plot(sigs, ts, a.t0, t1, os.path.join(b, "img", "wave_%s.png" % a.kind))


if __name__ == "__main__":
    main()
