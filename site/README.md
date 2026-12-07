# site/: your server and your PDK

Everything here except this README, the `*.example` templates and
`examples/` is git-ignored. It describes one person's server and process kit,
and can contain kit paths that a licence says not to share.

| File | What | Made by |
|---|---|---|
| `site.env` | server alias, workspace folder, CPUs, PVS location | `bin/c2v init`, then you |
| `pdk.sh` | the PDK profile ([docs/pdk-profile.md](../docs/pdk-profile.md)) | `bin/c2v init`, then you or your agent |
| `env.sh` | optional: sourced on the server before every stage (`module load ...`, PATH) | you |
| `hooks/oa_init.sh` | optional: kit start-up files for the Virtuoso workspace | you or your agent |
| `discovery.txt` | `bin/c2v discover`'s survey of the server | `bin/c2v discover` |

`examples/ams_c35b3/` is the tested profile for the ams C35B3C0 kit (hitkit
4.10). It holds paths relative to `$AMS_DIR`, plus cell and layer names;
nothing from the kit itself.
