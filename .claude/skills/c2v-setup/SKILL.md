---
name: c2v-setup
description: First-time setup of cadence-harness on a machine or a new Cadence server - SSH key and host alias, site/site.env, surveying the server (c2v discover), writing the PDK profile site/pdk.sh, and proving it with c2v doctor and the gcd example. Use when c2v doctor fails, when site/ is missing, or when the user moves to another server or PDK.
---

# c2v-setup

Goal: `bin/c2v doctor` passes and `bin/c2v run gcd all` gives PASS on every
stage. Do the steps in order and stop at the first one that needs the user.

## 1. SSH (only the user can do the password part)

1. Ask the user for the server's host name, port, user name and any jump
   host or VPN they need. Never ask for a password.
2. Check `~/.ssh/config` for an existing alias. If there is none, propose one
   (show it, and let the user add it). The template is in `docs/setup.md`,
   section 2, including the extra lines older servers need (OpenSSH 7.x).
3. If `~/.ssh/id_ed25519` doesn't exist, the user runs
   `ssh-keygen -t ed25519`, then the one command in docs/setup.md that
   installs the key. **That command asks for their password: the user types
   it, not you.**
4. Check: `ssh -o BatchMode=yes <alias> 'echo ok'` must print `ok`. Login
   banners are fine: c2v ignores everything before its own marker.

## 2. site/site.env

`bin/c2v init`, then set `C2V_HOST=<alias>` and `C2V_REMOTE=<folder>` (under
the user's home, no spaces; suggest `c2v_work`). Ask before choosing a
folder that already exists on the server.

## 3. Survey the server

`bin/c2v discover` (optionally with PDK root folders as arguments) writes
`site/discovery.txt`: the tools on PATH, environment variables that look like
install roots, and candidate PDK files (.lib, .lef, qrcTechFile, layer maps,
PVS decks, Spectre models, OpenAccess libraries, LEF sites and layers). It
only reads. If it finds no PDK, ask the user where the kit is installed.

## 4. Write site/pdk.sh

Fill it in from `site/discovery.txt`, following `docs/pdk-profile.md`
variable by variable. Rules:

- If the kit is ams C35B3 (hitkit 4.10), start from
  `site/examples/ams_c35b3/` (both `pdk.sh` and `hooks/oa_init.sh`).
- Slow `.lib` for setup, fast for hold, typical for synthesis. The tech LEF
  comes first in `PDK_LEF`.
- `PDK_SITE` and `PDK_ROUTING_LAYERS` come from the LEF (discovery lists them).
- Cell supply pin names: read them from the cell LEF (`PIN ... USE POWER`).
- Filler cells: read the cell list. If the kit's fillers have transistor
  schematics, list them in `PDK_LVS_PHYS_CELLS`.
- Anything you cannot determine: leave it empty and **ask the user**,
  quoting what you found. Never invent a path.
- If `pvs` on PATH is a Pegasus wrapper (doctor says so), find PVS's real
  install and set `C2V_PVS_HOME` in site/site.env.

## 5. Prove it

1. `bin/c2v doctor`: every required check `ok`, and every profile path exists.
2. `bin/c2v run gcd all`, then `bin/c2v wait gcd` (repeat while it exits 124).
3. Fix stage by stage with `c2v-debug`. Profile mistakes show up in a
   predictable order: `.lib`/LEF in syn and pnr, layer names in pnr, OA
   libraries and the layer map in oa, deck paths in lvs and drc, the QRC
   folder in pex, and model includes in spectre.
4. Block-level DRC: whole-die rules (metal density, top-metal fill) can't
   pass on a lone block. Add those rule names to `PDK_DRC_WAIVE`, with a
   comment, and tell the user which ones you waived and why.
5. Done when every stage of gcd PASSes. Tell the user the numbers.
