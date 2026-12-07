#!/usr/bin/env python3
"""Golden model for __TOP__: writes vectors.mem into the current folder.
Runs on the server before each simulation: standard-library Python 3.6 only."""
import random

rnd = random.Random(1)
with open("vectors.mem", "w") as fh:
    for _ in range(100):
        d = rnd.randrange(256)
        fh.write("%02x%02x\n" % (d, d))  # TODO: input, expected output
print("[INFO] wrote vectors.mem")
