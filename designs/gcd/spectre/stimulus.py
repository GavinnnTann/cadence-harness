#!/usr/bin/env python3
"""Transistor-level stimulus for gcd: a cycle-accurate Python model of
rtl/gcd.v runs a few vectors, and every output is checked after every clock
edge. Writes stimulus.json for flow/py/c2v_spectre.py. Python 3.6, stdlib."""
import json

W = 8
VECTORS = [(12, 18), (35, 14), (0, 9)]


class Gcd(object):
    """One rising edge of rtl/gcd.v per step()."""

    def __init__(self):
        self.a = self.b = self.result = 0
        self.running = self.done = 0

    def step(self, rst_n, start, a_i, b_i):
        if not rst_n:
            self.__init__()
            return
        done = 0
        if start and not self.running:
            self.a, self.b, self.running = a_i, b_i, 1
        elif self.running:
            if self.b == 0:
                self.result, done, self.running = self.a, 1, 0
            elif self.a < self.b:
                self.a, self.b = self.b, self.a
            else:
                self.a -= self.b
        self.done = done

    def outputs(self):
        return {"result_o": self.result, "done_o": self.done, "busy_o": self.running}


m = Gcd()
cycles = []


def cycle(**inp):
    full = {"rst_n": 1, "start": 0, "a_i": 0, "b_i": 0}
    full.update(inp)
    m.step(full["rst_n"], full["start"], full["a_i"], full["b_i"])
    cycles.append({"in": full, "expect": m.outputs()})


cycle(rst_n=0)
cycle(rst_n=0)
for a, b in VECTORS:
    cycle(start=1, a_i=a, b_i=b)
    while True:
        cycle(a_i=a, b_i=b)
        if m.done:
            break
    cycle()

json.dump({"period_ns": 20, "clock": "clk",
           "widths": {"a_i": W, "b_i": W, "result_o": W},
           "cycles": cycles}, open("stimulus.json", "w"), indent=1)
print("[INFO] stimulus.json: %d cycles" % len(cycles))
