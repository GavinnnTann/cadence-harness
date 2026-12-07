#!/usr/bin/env bash
# Site hook for the oa stage (copy to site/hooks/oa_init.sh). Runs in the
# Virtuoso workspace after cds.lib is written: the ams kit's start-up files,
# made the way its ams_cds launcher makes them, without starting Virtuoso.
set -euo pipefail
tmp=$(mktemp -d)
(cd "$tmp" && ams_cds -tech c35b3 -nocds -quiet -nologo < /dev/null > /dev/null 2>&1) || true
for f in .cdsinit .cdsinit_local .simrc assura_tech.lib pvtech.lib; do
  [ -f "$tmp/$f" ] && cp "$tmp/$f" . && chmod u+w "$f"
done
rm -rf "$tmp"
printf 'exactProcessOption C35B3C0\n' > .amsenv
echo "[INFO] ams start-up files written"
