#!/usr/bin/env python3
"""Transistor-level check of a clocked block with Spectre, from a cycle table.

    c2v_spectre.py dut   <netlist> <top>  -> dut.sp, dut_ports.json (from LVS's CDL or Quantus's DSPF)
    c2v_spectre.py make  stimulus.json    -> tb.scs, checks.json
    c2v_spectre.py check                  -> reads tb.raw, prints SPECTRE PASS|FAIL

stimulus.json (written by the design's DESIGN_SPECTRE_STIM command):
    {
      "period_ns": 20,            # clock period
      "clock": "clk",             # clock port
      "widths": {"a_i": 8},       # bus widths (ports not listed are 1 bit)
      "cycles": [                 # one entry per clock cycle
        {"in": {"rst_n": 0, "a_i": 12}, "expect": {"result_o": 0}},
        ...
      ]
    }
Cycle k: inputs change at k*T, the clock rises at k*T + T/2, and "expect"
holds the outputs after that edge, sampled just before (k+1)*T. That is the
same discipline as a testbench that drives and checks on the falling edge.
Inputs keep their last value; outputs not listed in a cycle are not checked.

Environment: PDK_SUPPLY_VOLTAGE (V), PDK_POWER_NET / PDK_GROUND_NET,
PDK_SPECTRE_MODEL_MAP, PDK_SPECTRE_DROP_MODELS, C2V_SPECTRE_BUS (testbench
bit naming, default "{name}_{bit}"), C2V_SPECTRE_LOAD_FF (output load, 50).

Runs on the server: Python 3.6+, standard library only.
"""
import json
import os
import re
import sys

EDGE_NS = 0.2


def env(name, default):
    v = os.environ.get(name, "")
    return v if v else default


def bits(name, width):
    if width <= 1:
        return [name]
    fmt = env("C2V_SPECTRE_BUS", "{name}_{bit}")
    return [fmt.format(name=name, bit=i) for i in range(width)]


def logical_lines(path):
    """SPICE/CDL lines with '+' continuations joined (comments kept as-is)."""
    out = []
    for raw in open(path, errors="replace"):
        line = raw.rstrip("\n")
        if line.startswith("+") and out and not out[-1].startswith("*"):
            out[-1] += " " + line[1:].strip()
        else:
            out.append(line)
    return out


def dut(src, top):
    """A transistor netlist (auCdl CDL from LVS, or Quantus DSPF) -> dut.sp,
    a SPICE include Spectre can read, and dut_ports.json (top's port order).

      - CDL instance lines "X1 a b / CELL p=v": the "/" goes;
      - subcircuit parameters used in W=/L= get declared (CDL leaves them implicit);
      - device models renamed by PDK_SPECTRE_MODEL_MAP ("nmos4=modn pmos4=modp");
      - devices whose model is in PDK_SPECTRE_DROP_MODELS are left out
        (e.g. well diodes that are reverse-biased anyway);
      - the block's supplies are declared .GLOBAL.
    """
    mmap = dict(e.split("=", 1) for e in env("PDK_SPECTRE_MODEL_MAP", "").split() if "=" in e)
    drop = set(env("PDK_SPECTRE_DROP_MODELS", "").split())
    power, ground = env("PDK_POWER_NET", "VDD"), env("PDK_GROUND_NET", "VSS")
    lines = logical_lines(src)
    out, ports, cur, dropped = [], None, None, 0
    sub_params = {}
    for line in lines:
        s = line.strip()
        up = s.upper()
        if not s or s.startswith("*") or up == ".PARAM":
            continue
        if up.startswith(".SUBCKT"):
            f = s.split()
            cur = f[1]
            sub_params[cur] = set()
            if cur == top:
                ports = [p for p in f[2:] if "=" not in p]
            out.append(s)
            continue
        if up.startswith(".ENDS"):
            cur = None
            out.append(s)
            continue
        c0 = s[0].upper()
        f = s.split()
        if c0 == "X" and " / " in s:
            s = s.replace(" / ", " ")
            f = s.split()
        if c0 == "M" and len(f) > 5:
            if f[5] in drop:
                dropped += 1
                continue
            f[5] = mmap.get(f[5], f[5])
            if cur:
                for kv in f[6:]:
                    if "=" in kv:
                        v = kv.split("=", 1)[1]
                        if v[:1].isalpha():
                            sub_params[cur].add(v)
            s = " ".join(f)
        elif c0 == "D" and len(f) > 3 and f[3] in drop:
            dropped += 1
            continue
        out.append(s)
    # Declare each subcircuit's implicit parameters on its .SUBCKT line.
    final = []
    for s in out:
        if s.upper().startswith(".SUBCKT"):
            name = s.split()[1]
            extra = " ".join("%s=1u" % p for p in sorted(sub_params.get(name, ())) if ("%s=" % p) not in s)
            s = s + (" " + extra if extra else "")
        final.append(s)
    if ports is None:
        sys.exit("[ERROR] no .SUBCKT %s in %s" % (top, src))
    with open("dut.sp", "w") as fh:
        fh.write("* dut.sp - %s, converted by c2v_spectre.py from %s\n" % (top, src))
        fh.write(".GLOBAL %s %s\n" % (power, ground))
        for s in final:
            # Long lines back into SPICE continuations.
            while len(s) > 1000:
                cut = s.rfind(" ", 0, 1000)
                final_part, s = s[:cut], "+ " + s[cut + 1:]
                fh.write(final_part + "\n")
            fh.write(s + "\n")
    json.dump({"top": top, "ports": ports}, open("dut_ports.json", "w"), indent=1)
    print("[INFO] dut.sp: %s with %d ports, %d devices dropped" % (top, len(ports), dropped))


def port_net(port):
    """CDL/DSPF port name (a_i<3>, a_i[3]) -> the testbench's net name."""
    m = re.match(r"^(.*?)[<\[](\d+)[>\]]$", port)
    if m:
        return env("C2V_SPECTRE_BUS", "{name}_{bit}").format(name=m.group(1), bit=int(m.group(2)))
    return port


def make(stim_path):
    st = json.load(open(stim_path))
    T = float(st["period_ns"])
    vdd = float(st.get("vdd", env("PDK_SUPPLY_VOLTAGE", "3.3")))
    power, ground = env("PDK_POWER_NET", "VDD"), env("PDK_GROUND_NET", "VSS")
    supply = st.get("supply", power)
    clk = st["clock"]
    widths = st.get("widths", {})
    cycles = st["cycles"]
    load = float(env("C2V_SPECTRE_LOAD_FF", "50"))

    # Bit-level input waveforms, holding the last value.
    inputs, outputs = [], []
    for c in cycles:
        for n in c.get("in", {}):
            if n not in inputs:
                inputs.append(n)
        for n in c.get("expect", {}):
            if n not in outputs:
                outputs.append(n)
    dp = json.load(open("dut_ports.json"))
    conn = []
    for p in dp["ports"]:
        conn.append("0" if p == ground else port_net(p))
    lines = ["// tb.scs - generated by c2v_spectre.py from %s" % stim_path,
             "simulator lang=spectre",
             "global 0",
             'include "models.scs"',
             "simulator lang=spice",
             '.include "dut.sp"',
             "simulator lang=spectre",
             "XDUT (%s) %s" % (" ".join(conn), dp["top"]),
             "VSUPPLY (%s 0) vsource dc=%g" % (supply, vdd),
             "VGROUND (%s 0) vsource dc=0" % ground,
             "VCLK (%s 0) vsource type=pulse val0=0 val1=%g delay=%gn rise=%gn fall=%gn width=%gn period=%gn"
             % (clk, vdd, T / 2, EDGE_NS, EDGE_NS, T / 2 - EDGE_NS, T)]
    for n in inputs:
        w = widths.get(n, 1)
        for b, net in enumerate(bits(n, w)):
            pts, prev = [], None
            val = 0
            for k, c in enumerate(cycles):
                if n in c.get("in", {}):
                    val = (int(c["in"][n]) >> b) & 1
                if prev is None:
                    pts.append((0.0, val * vdd))
                elif val != prev:
                    t = k * T
                    pts += [(t, prev * vdd), (t + EDGE_NS, val * vdd)]
                prev = val
            wave = " ".join("%.6e %g" % (t * 1e-9, v) for t, v in pts)
            lines.append("V_%s (%s 0) vsource type=pwl wave=[%s]" % (net.replace("<", "_").replace(">", ""), net, wave))
    save = [clk]
    for n in outputs:
        for net in bits(n, widths.get(n, 1)):
            lines.append("C_%s (%s 0) capacitor c=%gf" % (net, net, load))
            save.append(net)
    stop = len(cycles) * T
    lines += ["simOptions options temp=27 tnom=27 rawfmt=psfascii save=selected",
              "tran tran stop=%gn errpreset=moderate" % stop,
              "save %s VSUPPLY:p" % " ".join(save)]
    with open("tb.scs", "w") as fh:
        fh.write("\n".join(lines) + "\n")

    checks = []
    for k, c in enumerate(cycles):
        for n, v in c.get("expect", {}).items():
            checks.append({"cycle": k, "t_ns": (k + 1) * T - 3 * EDGE_NS, "port": n,
                           "bits": bits(n, widths.get(n, 1)), "value": int(v)})
    json.dump({"period_ns": T, "vdd": vdd, "clock": clk, "checks": checks, "stop_ns": stop},
              open("checks.json", "w"), indent=1)
    print("[INFO] tb.scs: %d cycles, %d input ports, %d checks" % (len(cycles), len(inputs), len(checks)))


def read_psfascii(path):
    """Spectre psfascii transient -> {signal: ([t], [v])}."""
    data, in_values, t = {}, False, None
    with open(path) as fh:
        for line in fh:
            s = line.strip()
            if not in_values:
                in_values = s == "VALUE"
                continue
            if s == "END":
                break
            if not s.startswith('"'):
                continue
            q = s.index('"', 1)
            name, rest = s[1:q], s[q + 1:].split()
            if not rest:
                continue
            try:
                val = float(rest[0])
            except ValueError:
                continue
            if name == "time":
                t = val
            elif t is not None:
                data.setdefault(name, ([], []))
                data[name][0].append(t)
                data[name][1].append(val)
    return data


def at(series, t):
    ts, vs = series
    lo, hi = 0, len(ts) - 1
    if t <= ts[0]:
        return vs[0]
    if t >= ts[-1]:
        return vs[-1]
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if ts[mid] <= t:
            lo = mid
        else:
            hi = mid
    f = (t - ts[lo]) / (ts[hi] - ts[lo]) if ts[hi] > ts[lo] else 0.0
    return vs[lo] + f * (vs[hi] - vs[lo])


def check():
    ck = json.load(open("checks.json"))
    vdd = ck["vdd"]
    raw = None
    for cand in ("tb.raw/tran.tran.tran", "tb.raw/tran.tran"):
        if os.path.exists(cand):
            raw = cand
    if raw is None:
        print("SPECTRE FAIL: no transient results (tb.raw/tran.tran.tran)")
        return 1
    data = read_psfascii(raw)
    hi, lo = 0.6 * vdd, 0.4 * vdd
    fails, n = [], 0
    for c in ck["checks"]:
        got, bad_level = 0, False
        for b, net in enumerate(c["bits"]):
            if net not in data:
                fails.append("signal %s not in the results (bus naming? C2V_SPECTRE_BUS)" % net)
                bad_level = True
                break
            v = at(data[net], c["t_ns"] * 1e-9)
            if v >= hi:
                got |= 1 << b
            elif v > lo:
                bad_level = True
                fails.append("cycle %d %s: %.2f V is between levels" % (c["cycle"], net, v))
        n += 1
        if not bad_level and got != c["value"]:
            fails.append("cycle %d %s = %d, expected %d" % (c["cycle"], c["port"], got, c["value"]))
    power = None
    for name in ("VSUPPLY:p", "VSUPPLY"):
        if name in data:
            ts, vs = data[name]
            # Average supply current over the run (trapezoids), times VDD.
            q = sum((ts[i + 1] - ts[i]) * (vs[i + 1] + vs[i]) / 2 for i in range(len(ts) - 1))
            power = abs(q / (ts[-1] - ts[0])) * vdd * 1e3 if ts[-1] > ts[0] else None
            break
    res = {"checks": n, "failures": fails[:50], "power_mw": power}
    json.dump(res, open("results.json", "w"), indent=1)
    for f in fails[:10]:
        print("  " + f)
    tail = ", %.3f mW" % power if power is not None else ""
    if fails:
        print("SPECTRE FAIL: %d of %d checks failed%s" % (len(fails), n, tail))
        return 1
    print("SPECTRE PASS: %d checks%s" % (n, tail))
    return 0


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "dut":
        dut(sys.argv[2], sys.argv[3])
    elif len(sys.argv) >= 3 and sys.argv[1] == "make":
        make(sys.argv[2])
    elif len(sys.argv) >= 2 and sys.argv[1] == "check":
        sys.exit(check())
    else:
        sys.exit(__doc__)
