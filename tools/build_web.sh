#!/usr/bin/env bash
# Rebuild the KROVOVI web export with mobile-friendly HTML post-processing.
#
#   tools/build_web.sh
#
# Override the Godot binary with GODOT_BIN=/path/to/godot if needed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

GODOT_BIN="${GODOT_BIN:-$HOME/Documents/tools/godot/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$GODOT_BIN" ]; then
	GODOT_BIN="$(command -v godot || true)"
fi
if [ -z "$GODOT_BIN" ] || [ ! -x "$GODOT_BIN" ]; then
	echo "error: Godot binary not found. Set GODOT_BIN." >&2
	exit 1
fi

mkdir -p builds/web
# Keep Godot from importing the exported files as project assets.
touch builds/.gdignore

echo "==> Exporting Web preset (release, single-threaded)"
# Godot 4.8 prints harmless exit-time chatter on headless shutdown; keep it out
# of the output while preserving the pipeline's exit status.
"$GODOT_BIN" --headless --path . --export-release "Web" builds/web/index.html 2>&1 \
	| grep -v -e "Stack underflow" -e "exit_function" || true

for f in index.html index.js index.wasm index.pck; do
	if [ ! -f "builds/web/$f" ]; then
		echo "error: export did not produce builds/web/$f" >&2
		exit 1
	fi
done

echo "==> Post-processing HTML/CSS for mobile browsers"
python3 tools/postprocess_web.py builds/web/index.html
rm -f builds/web/*.import

echo "==> Done: builds/web ($(du -sh builds/web | cut -f1))"
