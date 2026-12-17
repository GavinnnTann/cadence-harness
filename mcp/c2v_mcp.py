#!/usr/bin/env python3
"""cadence-harness MCP server: the c2v operations as MCP tools, for any agent
that speaks MCP (Claude Code via .mcp.json, Codex via .codex/config.toml, ...).

Each tool runs bin/c2v (bash) and returns its output; `status` returns the
stage verdicts as structured JSON, and `view_image` returns a picture the
agent can look at. Runs on the user's machine, over the same SSH as bin/c2v,
so the server needs nothing new.

    pip install -r requirements.txt     # the `mcp` package, Python 3.10+
    python mcp/c2v_mcp.py               # stdio transport (what the clients start)
"""
import json
import os
import re
import shutil
import subprocess
import sys

try:  # mcp 2.x renamed FastMCP to MCPServer
    from mcp.server.mcpserver import MCPServer as FastMCP, Image
    from mcp.server.mcpserver.exceptions import ToolError
except ImportError:  # mcp 1.x
    from mcp.server.fastmcp import FastMCP, Image
    from mcp.server.fastmcp.exceptions import ToolError

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C2V = os.path.join(ROOT, "bin", "c2v")
STAGES = "sim_rtl syn sim_syn pnr sim_pnr snap oa lvs drc pex spectre all front impl signoff".split()
NAME = re.compile(r"^[A-Za-z][A-Za-z0-9_]*$")

mcp = FastMCP(
    "c2v",
    instructions=(
        "Drive a Cadence digital flow (Xcelium, Genus, Innovus, Virtuoso, PVS, Quantus, Spectre) "
        "on a remote server. Read AGENTS.md in the repository first. Typical loop: run -> wait "
        "(repeat while it says still running) -> status -> pull -> view_image. Only status "
        "verdicts count as results."
    ),
)


def find_bash():
    """Git Bash on Windows (not WSL's bash.exe, which can't see this path), bash elsewhere."""
    env = os.environ.get("C2V_BASH")
    if env:
        return env
    if os.name == "nt":
        for p in (r"C:\Program Files\Git\bin\bash.exe", r"C:\Program Files (x86)\Git\bin\bash.exe",
                  os.path.expandvars(r"%LOCALAPPDATA%\Programs\Git\bin\bash.exe")):
            if os.path.exists(p):
                return p
        git = shutil.which("git")
        if git:
            cand = os.path.join(os.path.dirname(os.path.dirname(git)), "bin", "bash.exe")
            if os.path.exists(cand):
                return cand
    return shutil.which("bash") or "bash"


BASH = find_bash()


def c2v(*args, timeout=660):
    """Run bin/c2v; return (exit code, combined output)."""
    try:
        p = subprocess.run([BASH, C2V] + [str(a) for a in args], cwd=ROOT, capture_output=True,
                           text=True, encoding="utf-8", errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        return 124, "c2v %s timed out after %d s" % (" ".join(map(str, args)), timeout)
    return p.returncode, (p.stdout + p.stderr).strip()


def result(code, out):
    return out if code == 0 else "[exit %d]\n%s" % (code, out)


def check_name(design):
    if not NAME.match(design or ""):
        raise ToolError("design names are letters, digits and _, starting with a letter")


@mcp.tool()
def doctor() -> str:
    """Check the local tools, the SSH connection, the server's Cadence tools and the PDK profile.
    Run this first in a session; if it fails, follow the c2v-setup skill."""
    return result(*c2v("doctor", timeout=300))


@mcp.tool()
def list_designs() -> str:
    """The designs in designs/ here, and those already on the server."""
    return result(*c2v("list"))


@mcp.tool()
def new_design(design: str) -> str:
    """Scaffold designs/<design> from the template (spec, RTL, testbench, golden model, SDC)."""
    check_name(design)
    return result(*c2v("new", design))


@mcp.tool()
def run(design: str, stages: list[str], overrides: dict[str, str] | None = None) -> str:
    """Push the sources and start stages on the server, detached; returns at once.

    stages: any of sim_rtl syn sim_syn pnr sim_pnr snap oa lvs drc pex spectre,
    or a group: front, impl, signoff, all. A job stops at the first stage that fails.
    overrides: settings for this run only, e.g. {"C2V_SPECTRE_VIEW": "pex", "DESIGN_UTIL": "0.5"}.
    Then call wait(design)."""
    check_name(design)
    bad = [s for s in stages if s not in STAGES]
    if bad or not stages:
        raise ToolError("unknown stages %s (known: %s)" % (bad, " ".join(STAGES)))
    extra = []
    for k, v in (overrides or {}).items():
        if not re.match(r"^[A-Z][A-Z0-9_]*$", k) or re.search(r"[\s'\"`$;&|]", str(v)):
            raise ToolError("override %s=%s: NAME must be upper case, value without spaces or quotes" % (k, v))
        extra.append("%s=%s" % (k, v))
    return result(*c2v("run", design, *stages, *extra, timeout=300))


@mcp.tool()
def wait(design: str, seconds: int = 540) -> str:
    """Block until the design's job finishes (at most `seconds`), then return the verdicts.
    If it says 'still running', call wait again."""
    check_name(design)
    seconds = max(30, min(int(seconds), 3000))
    return result(*c2v("wait", design, seconds, timeout=seconds + 120))


@mcp.tool()
def status(design: str) -> str:
    """Every stage's verdict as JSON: verdict (PASS/WARN/FAIL), summary, problems,
    warnings, metrics (slack, area, power, LVS result, DRC counts ...). These are
    the only results that count."""
    check_name(design)
    code, out = c2v("status", design, "--json")
    if code != 0:
        return result(code, out)
    text = c2v("status", design)[1]
    try:
        data = json.loads(out)
    except ValueError:
        return out
    return json.dumps({"overview": text, "stages": data}, indent=1)


@mcp.tool()
def log(design: str, stage: str, lines: int = 60, grep: str = "") -> str:
    """The end of a stage's log on the server ('job' for the job log), or only the
    lines matching an extended regex `grep` (e.g. 'ERROR|\\*E,|FAIL')."""
    check_name(design)
    if stage != "job" and stage not in STAGES:
        raise ToolError("unknown stage")
    args = ["log", design, stage, max(1, min(int(lines), 2000))]
    if grep:
        args.append(grep)
    return result(*c2v(*args))


@mcp.tool()
def pull(design: str, outputs: bool = False, waves: bool = False) -> str:
    """Bring designs/<design>/build/{status,rpt,log,img} home; outputs=True adds netlists,
    SDF, DEF, LEF, .lib, GDS (.gz) and DSPF; waves=True adds the testbenches' VCDs."""
    check_name(design)
    args = ["pull", design] + (["--out"] if outputs else []) + (["--wave"] if waves else [])
    return result(*c2v(*args, timeout=600))


@mcp.tool()
def stop(design: str) -> str:
    """Kill the design's running job (frees the licences)."""
    check_name(design)
    return result(*c2v("stop", design))


@mcp.tool()
def remote_shell(command: str) -> str:
    """Run a bash command on the server inside the c2v workspace (~/$C2V_REMOTE).
    For looking at logs and files; do not modify anything outside the workspace."""
    return result(*c2v("sh", command, timeout=300))


@mcp.tool()
def list_images(design: str) -> str:
    """The pictures pulled for a design (designs/<design>/build/img)."""
    check_name(design)
    d = os.path.join(ROOT, "designs", design, "build", "img")
    if not os.path.isdir(d):
        return "no pictures yet: run the snap/oa stages, then pull"
    return "\n".join(sorted(f for f in os.listdir(d) if f.endswith(".png")))


@mcp.tool()
def view_image(design: str, name: str) -> Image:
    """Return a pulled picture (e.g. pnr_layout.png) so you can look at it."""
    check_name(design)
    if not re.match(r"^[\w.-]+\.png$", name):
        raise ToolError("name is a .png file from list_images")
    path = os.path.join(ROOT, "designs", design, "build", "img", name)
    if not os.path.exists(path):
        raise ToolError("no such picture; call list_images")
    return Image(path=path)


@mcp.tool()
def report(design: str) -> str:
    """Write designs/<design>/build/REPORT.md from the pulled verdicts and pictures, and return it."""
    check_name(design)
    p = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "c2v_report.py"), design],
                       cwd=ROOT, capture_output=True, text=True)
    path = os.path.join(ROOT, "designs", design, "build", "REPORT.md")
    if p.returncode != 0 or not os.path.exists(path):
        return p.stdout + p.stderr
    with open(path, encoding="utf-8") as fh:
        return fh.read()


if __name__ == "__main__":
    mcp.run()
