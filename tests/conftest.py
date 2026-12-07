import json
import os
import shutil
import subprocess
import sys

import pytest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIX = os.path.join(ROOT, "tests", "fixtures")
sys.path.insert(0, os.path.join(ROOT, "flow", "py"))
sys.path.insert(0, os.path.join(ROOT, "tools"))


@pytest.fixture
def build(tmp_path):
    """A copy of a real (scrubbed) passing gcd build to run verdicts on."""
    dst = tmp_path / "build"
    shutil.copytree(os.path.join(FIX, "gcd_pass"), str(dst))
    return dst


def verdict(build_dir, stage, rc=0, env=None):
    e = dict(os.environ, DESIGN_TOP="gcd")
    e.update(env or {})
    subprocess.run([sys.executable, os.path.join(ROOT, "flow", "py", "c2v_summary.py"), stage,
                    str(build_dir), "--rc", str(rc)], check=True, env=e)
    with open(os.path.join(str(build_dir), "status", stage + ".json")) as fh:
        js = json.load(fh)
    with open(os.path.join(str(build_dir), "status", stage)) as fh:
        line = fh.read()
    return js, line
