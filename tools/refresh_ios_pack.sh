#!/usr/bin/env bash
# Re-export only the game pack (builds/ios/Krovovi.pck) from Godot source.
#
# tools/ios_deploy.sh installs this as a Build pre-action in the generated
# Krovovi scheme, so pressing Run in Xcode always ships the current GDScript,
# scenes and assets. The Xcode project itself is never rewritten here (it may
# be open in Xcode); regenerate it with `tools/ios_deploy.sh --export-only`.
#
# Xcode ignores pre-action exit codes, so failures are reported with a macOS
# notification and in builds/ios/pack_refresh.log.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

LOG="$ROOT/builds/ios/pack_refresh.log"
PCK="$ROOT/builds/ios/Krovovi.pck"
mkdir -p "$(dirname "$LOG")"
exec >"$LOG" 2>&1
echo "pack refresh $(date '+%Y-%m-%d %H:%M:%S')"

fail() {
	echo "FAILED: $*"
	osascript -e "display notification \"$*\" with title \"KROVOVI pack refresh failed\" subtitle \"Xcode is building the previous Krovovi.pck\"" >/dev/null 2>&1 || true
	exit 1
}

[ -f "$ROOT/tools/local-signing.cfg" ] && source "$ROOT/tools/local-signing.cfg"
GODOT_BIN="${GODOT_BIN:-$HOME/Documents/tools/godot/Godot.app/Contents/MacOS/Godot}"
[ -x "$GODOT_BIN" ] || fail "Godot binary not found (set GODOT_BIN in tools/local-signing.cfg)"
[ -f "$PCK" ] || fail "builds/ios is not exported; run tools/ios_deploy.sh --export-only"

"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || fail "Godot import failed"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
if ! "$GODOT_BIN" --headless --path . --export-pack iOS "$TMP/Krovovi.pck"; then
	fail "Godot --export-pack iOS failed (see builds/ios/pack_refresh.log)"
fi
[ -s "$TMP/Krovovi.pck" ] || fail "Godot produced an empty pack"

# Replace only when the content changed, so unchanged code keeps Xcode's
# incremental build (no re-copy, re-sign or reinstall of the pack).
if cmp -s "$TMP/Krovovi.pck" "$PCK"; then
	echo "unchanged"
else
	mv -f "$TMP/Krovovi.pck" "$PCK"
	echo "updated $(du -h "$PCK" | cut -f1)"
fi
