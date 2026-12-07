@AGENTS.md

## Claude Code specifics

- The skills in `.claude/skills/` are mirrors of `.agents/skills/` (which is
  where Codex looks). Edit `.agents/skills/` and run
  `python tools/sync_skills.py`. A test fails if the two drift apart.
- `.mcp.json` registers the `c2v` MCP server (`mcp/c2v_mcp.py`). Its tools
  do what `bin/c2v` does and return structured verdicts. Use them, or `bin/c2v`
  through Bash: the result is the same.
- Long jobs: start with `bin/c2v run`, then call `bin/c2v wait <d>` with a
  Bash timeout of 600000 ms. It returns before 10 minutes, so call it again
  while it exits with 124.
- To see a layout or waveform, Read the PNG under `designs/<d>/build/img/`.
- On Windows the Bash tool is Git Bash: `bin/c2v` works there as-is.
