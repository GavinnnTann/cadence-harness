# Setup

You do this once per machine and server. It takes about 15 minutes, most of
it waiting for the example to run. Your agent can do every step except
typing your password (the `c2v-setup` skill): open the repo and say
"set up cadence-harness for my server".

## 1. What you need

**On your machine** (Windows, macOS or Linux):

- Git, plus **Git Bash** on Windows (it comes with Git for Windows). `bin/c2v`
  is a bash script.
- OpenSSH (included in Windows 10+, macOS and Linux).
- Python 3.10+, only for the MCP server and the local plots:
  `pip install -r requirements.txt`.
- VS Code with Claude Code or Codex (the extensions are recommended in
  `.vscode/extensions.json`), or either agent in a terminal.

**On the server:**

- An account that can run the Cadence tools from its login shell. bash and
  csh/tcsh both work; c2v doesn't care what the login prints.
- The tools you want to use: Xcelium (`xrun`), Genus and Innovus for the
  digital flow; Virtuoso (`def2oa`, `strmout`, `ihdl`, `si`), PVS, Quantus
  and Spectre for the transistor-level stages.
- Python 3 (3.6 is enough) and `xvfb-run` (for layout pictures). Neither
  needs admin rights. c2v installs nothing on the server.
- A PDK with liberty timing, LEF, OpenAccess cell libraries with layout and
  transistor schematics, and PVS rule decks.

You do not need VS Code Remote-SSH. Many EDA servers are too old for it: it
needs glibc 2.28, and RHEL/CentOS 7 has 2.17.

## 2. SSH: a key, an alias, and your password exactly once

c2v uses `ssh -o BatchMode=yes`, which never asks for a password. So you
install a key once. **Never give your password to an agent.**

**a. Make a key** (skip this if `~/.ssh/id_ed25519` exists):

```bash
ssh-keygen -t ed25519            # Enter for the default path; a passphrase is optional
```

**b. Add an alias** to `~/.ssh/config` (on Windows that's
`C:\Users\<you>\.ssh\config`):

```
Host myeda
    HostName eda.example.edu        # the server
    User jdoe                       # your login there
    Port 22
    # Older servers (OpenSSH 7.x) may need these too:
    # KexAlgorithms +diffie-hellman-group14-sha1
    # HostKeyAlgorithms +ssh-rsa
    # PubkeyAcceptedAlgorithms +ssh-rsa
    # Through a gateway:
    # ProxyJump jdoe@gateway.example.edu
```

**c. Install the key.** This is the one command that asks for your password.

```bash
# Git Bash, macOS, Linux:
cat ~/.ssh/id_ed25519.pub | ssh myeda "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```

```powershell
# Windows PowerShell:
Get-Content $env:USERPROFILE\.ssh\id_ed25519.pub | ssh myeda "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```

**d. Check.** This must print `ok` without asking anything:

```bash
ssh -o BatchMode=yes myeda 'echo ok'
```

If it still asks for a password, the permissions are usually the cause:
`~/.ssh` must be `drwx------` and `authorized_keys` must be `-rw-------`.

A login banner or message of the day is fine. c2v only reads what comes after
its own marker line, which is also why it never uses `scp` or `sftp` (a
banner breaks both).

## 3. Point c2v at the server

```bash
bin/c2v init                    # creates site/site.env and site/pdk.sh (git-ignored)
```

Edit `site/site.env`:

```bash
C2V_HOST=myeda                  # the alias from step 2
C2V_REMOTE=c2v_work             # your workspace, under your home on the server, no spaces
C2V_CPUS=4
```

c2v creates `~/c2v_work` on the first push and writes nothing outside it.

## 4. The PDK profile

`site/pdk.sh` holds every process-specific value: libraries, LEF, layer
names, cell names, rule decks and models. Two ways to fill it in:

- **Ask your agent:** "set up the PDK profile". It runs `bin/c2v discover`,
  which surveys the server read-only and writes `site/discovery.txt`, then
  fills in the profile and asks you about anything it can't determine.
- **By hand**, with [pdk-profile.md](pdk-profile.md). There is a worked
  example for the ams C35B3 kit in `site/examples/ams_c35b3/`.

## 5. Check, then run the example

```bash
bin/c2v doctor                  # local tools, SSH, the server's tools, every profile path
bin/c2v run gcd all             # the example design, RTL to extracted layout
bin/c2v wait gcd                # prints the verdicts; run it again if it says still running
bin/c2v run gcd spectre         # transistor-level simulation
bin/c2v pull gcd                # reports and pictures -> designs/gcd/build/
```

When every stage of `gcd` says PASS, the setup is done. If one doesn't,
ask your agent to debug it (`c2v-debug`). The usual causes are listed in
[traps.md](traps.md).

## 6. The MCP server (optional)

`bin/c2v` alone is enough for an agent with a shell. The MCP server gives
the same operations as typed tools, plus `view_image` for agents that
can't open files:

- **Claude Code** reads `.mcp.json` and asks you once to approve the `c2v`
  server.
- **Codex** reads `.codex/config.toml` once you trust the project. Otherwise
  copy its `[mcp_servers.c2v]` table into `~/.codex/config.toml`, with an
  absolute path.

Both start `python mcp/c2v_mcp.py`, which needs `pip install -r requirements.txt`.
On Windows, the server finds Git Bash by itself. To use another bash, set
`C2V_BASH`.
