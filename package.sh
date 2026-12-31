#!/usr/bin/env bash
# Build the Thunderstore upload zip for Hooked.
# Produces dist/Hooked-<version>.zip with the layout GDWeave mod managers expect:
#   manifest.json, icon.png, README.md  (Thunderstore metadata, at the zip root)
#   GDWeave/mods/wiredpink.Hooked/...   (the actual mod)
set -euo pipefail
cd "$(dirname "$0")"
VER=$(python3 -I -c "import json;print(json.load(open('manifest.json'))['version_number'])")
OUT="dist/Hooked-${VER}.zip"
rm -rf dist _pkg
mkdir -p "_pkg/GDWeave/mods/wiredpink.Hooked" dist
cp manifest.json icon.png README.md _pkg/
cp wiredpink.Hooked/main.gd wiredpink.Hooked/manifest.json wiredpink.Hooked/wiredpink.Hooked.pck \
   _pkg/GDWeave/mods/wiredpink.Hooked/
( cd _pkg && zip -qr "../$OUT" . )
rm -rf _pkg
echo "built $OUT"
unzip -l "$OUT"
