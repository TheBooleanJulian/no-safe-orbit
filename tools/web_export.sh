#!/usr/bin/env bash
# Builds the browser (Web) version of No Safe Orbit into build/web.
#
#   GODOT=/path/to/godot bash tools/web_export.sh
#
# Single-threaded export (no SharedArrayBuffer, so no COOP/COEP headers
# needed). Serve build/web over HTTP with the .wasm MIME type
# application/wasm; see docs/WEB.md.
#
# Needs Godot's export templates for this engine version (Editor -> Manage
# Export Templates). It never uploads.
set -euo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
OUT=build/web
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)

rm -rf "$OUT"
mkdir -p "$OUT"

"$GODOT" --headless --path . --export-release "Web" "$OUT/index.html" \
	|| { echo "Web export failed - are the Godot export templates for this version installed? (Editor -> Manage Export Templates)"; exit 1; }
for f in index.html index.js index.wasm index.pck; do
	if [ ! -s "$OUT/$f" ]; then
		echo "$OUT/$f is missing - are the Web export templates installed?"
		exit 1
	fi
done
echo "No Safe Orbit $VERSION exported for the web to $OUT"
echo "Test locally:  python -m http.server 8000 --directory $OUT   then open http://localhost:8000/"
