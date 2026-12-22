#!/usr/bin/env bash
# Rebuild KROVOVI without replacing the previous build on export failure.
# Optionally set WEB_OUTPUT_DIR for an uncommitted test export.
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
OUT="${WEB_OUTPUT_DIR:-$ROOT/builds/web}"
mkdir -p "$(dirname "$OUT")"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/krovovi-web.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

echo "==> Importing project assets"
"$GODOT_BIN" --headless --path "$ROOT" --editor --import >"$STAGE/import.log" 2>&1 || {
  cat "$STAGE/import.log" >&2; exit 1;
}
echo "==> Exporting Web preset (release, single-threaded)"
"$GODOT_BIN" --headless --path "$ROOT" --export-release Web "$STAGE/index.html" >"$STAGE/export.log" 2>&1 || {
  cat "$STAGE/export.log" >&2; exit 1;
}
for f in index.html index.js index.wasm index.pck; do
  if [ ! -s "$STAGE/$f" ]; then
    cat "$STAGE/export.log" >&2
    echo "error: export did not produce $f; install matching Godot export templates" >&2
    exit 1
  fi
done
python3 tools/postprocess_web.py "$STAGE/index.html"
mkdir -p "$OUT"
for f in "$STAGE"/index.*; do
  case "$f" in *.import) continue ;; esac
  cp "$f" "$OUT/"
done
echo "==> Adding web manifest, icons, monetization bridge and service worker"
for f in manifest.webmanifest vercel.json monetization_bridge.js icon-192.png icon-512.png icon-maskable-512.png; do
  cp "$ROOT/web/$f" "$OUT/$f"
done
STAMP="$(python3 - "$OUT/index.pck" <<'PY'
import hashlib, pathlib, sys
print(hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest()[:12])
PY
)"
sed "s/__BUILD__/$STAMP/" "$ROOT/web/sw.js" > "$OUT/sw.js"
echo "==> Done: $OUT ($(du -sh "$OUT" | cut -f1))"
python3 - "$OUT" <<'PY'
import gzip, pathlib, sys
for path in sorted(pathlib.Path(sys.argv[1]).glob("index.*")):
    if path.suffix not in {".wasm", ".pck", ".js"}:
        continue
    source = path.read_bytes()
    print(f"{path.name}: {len(source):,} bytes raw / {len(gzip.compress(source, compresslevel=6, mtime=0)):,} gzip (estimate)")
PY
