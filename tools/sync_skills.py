#!/usr/bin/env python3
"""Mirror .agents/skills (Codex, the source) into .claude/skills (Claude Code).

    python tools/sync_skills.py          copy
    python tools/sync_skills.py --check  exit 1 if they differ (used by the tests)

A copy, not a symlink: Git on Windows checks symlinks out as text files
unless Developer Mode is on.
"""
import filecmp
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, ".agents", "skills")
DST = os.path.join(ROOT, ".claude", "skills")


def differences():
    diffs = []
    for base, _, files in os.walk(SRC):
        for f in files:
            s = os.path.join(base, f)
            d = os.path.join(DST, os.path.relpath(s, SRC))
            if not os.path.exists(d) or not filecmp.cmp(s, d, shallow=False):
                diffs.append(os.path.relpath(s, SRC))
    for base, _, files in os.walk(DST):
        for f in files:
            d = os.path.join(base, f)
            if not os.path.exists(os.path.join(SRC, os.path.relpath(d, DST))):
                diffs.append("(extra) " + os.path.relpath(d, DST))
    return diffs


def main():
    if "--check" in sys.argv:
        d = differences()
        for x in d:
            print("differs: " + x)
        return 1 if d else 0
    if os.path.isdir(DST):
        shutil.rmtree(DST)
    shutil.copytree(SRC, DST)
    print("copied .agents/skills -> .claude/skills")
    return 0


if __name__ == "__main__":
    sys.exit(main())
