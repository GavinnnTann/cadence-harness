"""SKILL files: balanced parentheses outside strings and comments. One extra
')' closes a let() early and every later line fails with 'unbound variable'."""
import glob
import os

from conftest import ROOT


def depth_profile(text):
    depth, neg_line, in_str = 0, None, False
    for ln, line in enumerate(text.splitlines(), 1):
        i = 0
        while i < len(line):
            c = line[i]
            if in_str:
                if c == "\\":
                    i += 1
                elif c == '"':
                    in_str = False
            elif c == '"':
                in_str = True
            elif c == ";":
                break
            elif c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth < 0 and neg_line is None:
                    neg_line = ln
            i += 1
    return depth, neg_line


def test_skill_parens_balanced():
    files = glob.glob(os.path.join(ROOT, "flow", "skill", "*.il"))
    assert files
    for f in files:
        with open(f) as fh:
            depth, neg = depth_profile(fh.read())
        assert depth == 0 and neg is None, "%s: depth %d, goes negative at line %s" % (f, depth, neg)


def test_checker_catches_extra_paren():
    assert depth_profile("let( (a)\n  a = 1))\nexit()")[1] == 2
