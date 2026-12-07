"""Repository hygiene: shell syntax, LF endings, skills mirrored, the CLI
answers, and nothing site-specific committed."""
import os
import shutil
import subprocess
import sys

import pytest

from conftest import ROOT

BASH = shutil.which("bash")
SHELL = ["bin/c2v", "flow/run.sh"] + ["flow/stages/" + f for f in os.listdir(os.path.join(ROOT, "flow", "stages"))] \
    + ["flow/server/" + f for f in os.listdir(os.path.join(ROOT, "flow", "server"))]


def tracked():
    """What a commit would hold: tracked files plus untracked ones not ignored."""
    out = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"],
                         cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return out.splitlines()


@pytest.mark.skipif(not BASH, reason="no bash")
def test_shell_syntax():
    for f in SHELL:
        r = subprocess.run([BASH, "-n", f], cwd=ROOT, capture_output=True, text=True)
        assert r.returncode == 0, f + ": " + r.stderr


def test_server_side_python_is_36_compatible():
    """flow/py and the designs' generators run on the server's Python 3.6."""
    import ast
    files = [os.path.join(ROOT, "flow", "py", f) for f in os.listdir(os.path.join(ROOT, "flow", "py"))]
    for b, _, fs in os.walk(os.path.join(ROOT, "designs")):
        files += [os.path.join(b, f) for f in fs if f.endswith(".py") and "build" not in b]
    for f in [x for x in files if x.endswith(".py")]:
        src = open(f, encoding="utf-8").read()
        tree = ast.parse(src)
        for node in ast.walk(tree):
            assert type(node).__name__ not in ("NamedExpr", "Match"), f
            if isinstance(node, (ast.Import, ast.ImportFrom)):
                mods = [a.name for a in node.names] + [getattr(node, "module", None) or ""]
                assert not any(m.split(".")[0] in ("dataclasses", "numpy") for m in mods), f


def test_lf_endings():
    for f in tracked():
        p = os.path.join(ROOT, f)
        if os.path.isfile(p) and not f.endswith((".png", ".gz", ".gds")):
            assert b"\r\n" not in open(p, "rb").read(), f


def test_skills_mirrored():
    r = subprocess.run([sys.executable, "tools/sync_skills.py", "--check"], cwd=ROOT, capture_output=True, text=True)
    assert r.returncode == 0, r.stdout


def test_skills_have_frontmatter():
    d = os.path.join(ROOT, ".agents", "skills")
    for name in os.listdir(d):
        text = open(os.path.join(d, name, "SKILL.md"), encoding="utf-8").read()
        assert text.startswith("---\nname: %s\ndescription: " % name), name


@pytest.mark.skipif(not BASH, reason="no bash")
def test_cli_help_and_new(tmp_path):
    r = subprocess.run([BASH, "bin/c2v", "help"], cwd=ROOT, capture_output=True, text=True)
    assert r.returncode == 0 and "c2v run" in r.stdout
    # `new` in a throwaway copy of the repo layout
    for d in ("bin", "flow"):
        shutil.copytree(os.path.join(ROOT, d), str(tmp_path / d))
    (tmp_path / "designs").mkdir()
    r = subprocess.run([BASH, "bin/c2v", "new", "my_alu"], cwd=str(tmp_path), capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
    d = tmp_path / "designs" / "my_alu"
    assert (d / "rtl" / "my_alu.v").exists() and (d / "tb" / "tb_my_alu.sv").exists()
    assert "__TOP__" not in (d / "design.sh").read_text()
    r = subprocess.run([BASH, "bin/c2v", "new", "bad name"], cwd=str(tmp_path), capture_output=True, text=True)
    assert r.returncode != 0


def test_no_site_specific_files_tracked():
    for f in tracked():
        assert not f.startswith("site/") or f.startswith("site/examples/") or f in (
            "site/README.md", "site/site.env.example", "site/pdk.sh.example"), f
        assert "/build/" not in f, f
        # Test fixtures are scrubbed or synthetic stand-ins (see tests/fixtures/README.md).
        if not f.startswith("tests/fixtures/"):
            assert not f.endswith((".gds", ".gds.gz", ".dspf", ".cdl")), f
