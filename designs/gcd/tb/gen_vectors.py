#!/usr/bin/env python3
"""Golden model for gcd: writes vectors.mem (one "aabbrr" hex line per test)
into the current folder. Runs on the server before each simulation, so it
must stay standard-library Python 3.6."""
import math
import random

W = 8
N_RANDOM = 190

edge = [(0, 0), (0, 5), (5, 0), (1, 1), (255, 255), (255, 1), (1, 255),
        (128, 64), (17, 13), (255, 254)]
rnd = random.Random(2026)
pairs = edge + [(rnd.randrange(1 << W), rnd.randrange(1 << W)) for _ in range(N_RANDOM)]

with open("vectors.mem", "w") as fh:
    for a, b in pairs:
        fh.write("%02x%02x%02x\n" % (a, b, math.gcd(a, b)))
print("[INFO] wrote %d vectors to vectors.mem" % len(pairs))
