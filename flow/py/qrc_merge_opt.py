#!/usr/bin/env python3
"""Merge a Quantus option that a kit's QRC setup repeats into one
comma-separated occurrence.   qrc_merge_opt.py <-option> <file...>

Some kits write  -opt A -opt B -opt C ; newer Quantus wants  -opt A,B,C .
Standard library only (runs on the server, Python 3.6+).
"""
import re
import sys


def merge(text, opt):
    pat = re.compile(r"(?:%s\s+\S+\s*)+" % re.escape(opt))

    def repl(m):
        vals = re.findall(re.escape(opt) + r"\s+(\S+)", m.group(0))
        return "%s %s " % (opt, ",".join(vals))

    return pat.sub(repl, text)


def main(argv):
    opt, files = argv[1], argv[2:]
    for f in files:
        with open(f) as fh:
            s = fh.read()
        t = merge(s, opt)
        if t != s:
            with open(f, "w") as fh:
                fh.write(t)
            print("[INFO] merged %s in %s" % (opt, f))


if __name__ == "__main__":
    main(sys.argv)
