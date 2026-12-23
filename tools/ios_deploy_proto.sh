#!/usr/bin/env bash
# Side-by-side iPhone installer for the KROVOVI Escape & Puzzles prototype
# (v2.1.0-proto, build 17). Uses distinct bundle ID
# `com.ismailalibegovic.krovovi.escape` and Home Screen display name
# `Krovovi E&P` so it installs ALONGSIDE existing KROVOVI builds on your
# physical iPhone without overwriting other prototypes or deleting existing saves.
#
#   tools/ios_deploy_proto.sh                    # export, build, install, launch (primary device)
#   tools/ios_deploy_proto.sh --device secondary # use KROVOVI_DEVICE_SECONDARY
#   tools/ios_deploy_proto.sh --device <UDID>    # any paired device
#   tools/ios_deploy_proto.sh --export-only      # regenerate builds/ios-proto only
#   tools/ios_deploy_proto.sh --no-export        # rebuild/reinstall existing builds/ios-proto
#   tools/ios_deploy_proto.sh --build-only       # export + build, no install/launch
#   tools/ios_deploy_proto.sh --console          # launch attached and stream stdout
#
# Reuses tools/local-signing.cfg (gitignored); see tools/local-signing.cfg.example.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

LOCAL_CFG="$ROOT/tools/local-signing.cfg"
if [ -f "$LOCAL_CFG" ]; then
	# shellcheck disable=SC1090
	source "$LOCAL_CFG"
fi

GODOT_BIN="${GODOT_BIN:-$HOME/Documents/tools/godot/Godot.app/Contents/MacOS/Godot}"
[ -x "$GODOT_BIN" ] || GODOT_BIN="$(command -v godot || true)"

PROJECT_DIR="$ROOT/builds/ios-proto"
XCODEPROJ="$PROJECT_DIR/KrovoviProto.xcodeproj"
DERIVED_ROOT="$ROOT/builds/ios-proto-derived"
BUNDLE_ID="com.ismailalibegovic.krovovi.escape"
DISPLAY_NAME="Krovovi E&P"

DO_EXPORT=1
DO_BUILD=1
DO_INSTALL=1
CONSOLE=0
GODOT_EXPORT="--export-debug"
XC_CONFIG="Debug"
DEVICE_CHOICE="primary"

while [ $# -gt 0 ]; do
	case "$1" in
		--device) DEVICE_CHOICE="${2:?--device needs primary, secondary or a UDID}"; shift ;;
		--export-only) DO_BUILD=0; DO_INSTALL=0 ;;
		--no-export) DO_EXPORT=0 ;;
		--build-only) DO_INSTALL=0 ;;
		--console) CONSOLE=1 ;;
		--release) GODOT_EXPORT="--export-release"; XC_CONFIG="Release" ;;
		-h|--help) sed -n '2,17p' "$0"; exit 0 ;;
		*) echo "error: unknown option $1" >&2; exit 2 ;;
	esac
	shift
done

die() { echo "error: $*" >&2; exit 1; }
step() { echo "==> $*"; }

# --- 1. Export from Godot ("iOS Proto" preset) --------------------------------
if [ "$DO_EXPORT" -eq 1 ]; then
	[ -n "$GODOT_BIN" ] && [ -x "$GODOT_BIN" ] || die "Godot binary not found. Set GODOT_BIN."
	step "Import (refresh .godot cache)"
	"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || die "Godot import failed"

	step "Godot $GODOT_EXPORT 'iOS Proto' -> builds/ios-proto (bundle: $BUNDLE_ID)"
	rm -rf "$PROJECT_DIR"
	mkdir -p "$PROJECT_DIR"
	EXPORT_LOG="$(mktemp -t krovovi-ios-proto-export.XXXXXX)"
	if ! "$GODOT_BIN" --headless --path . "$GODOT_EXPORT" "iOS Proto" "$XCODEPROJ" >"$EXPORT_LOG" 2>&1; then
		grep -E "ERROR|error" "$EXPORT_LOG" | head -20 >&2
		die "Godot iOS Proto export failed (full log: $EXPORT_LOG)"
	fi
	[ -f "$XCODEPROJ/project.pbxproj" ] && [ -f "$PROJECT_DIR/KrovoviProto.pck" ] \
		|| die "export finished but builds/ios-proto is incomplete (log: $EXPORT_LOG)"
	rm -f "$EXPORT_LOG"

	step "Post-export: Home Screen display name '$DISPLAY_NAME' (side-by-side identification)"
	python3 -I - "$PROJECT_DIR/KrovoviProto/KrovoviProto-Info.plist" "$DISPLAY_NAME" <<'PY'
import plistlib, sys
from pathlib import Path
p = Path(sys.argv[1])
if p.exists():
    with p.open("rb") as f:
        data = plistlib.load(f)
    data["CFBundleDisplayName"] = sys.argv[2]
    with p.open("wb") as f:
        plistlib.dump(data, f)
PY

	if [ -n "${KROVOVI_TEAM_ID:-}" ]; then
		step "Post-export: local signing team $KROVOVI_TEAM_ID"
		if [ "$(uname -s)" = "Darwin" ]; then
			sed -i '' -E "s/DEVELOPMENT_TEAM = [A-Z0-9]+;/DEVELOPMENT_TEAM = $KROVOVI_TEAM_ID;/g" "$XCODEPROJ/project.pbxproj"
		else
			sed -i -E "s/DEVELOPMENT_TEAM = [A-Z0-9]+;/DEVELOPMENT_TEAM = $KROVOVI_TEAM_ID;/g" "$XCODEPROJ/project.pbxproj"
		fi
	fi
else
	[ -f "$XCODEPROJ/project.pbxproj" ] || die "builds/ios-proto does not exist; run without --no-export first"
fi

[ "$DO_BUILD" -eq 1 ] || { echo "Exported side-by-side prototype: $XCODEPROJ (bundle: $BUNDLE_ID, display: $DISPLAY_NAME)"; exit 0; }

[ -n "${KROVOVI_TEAM_ID:-}" ] || die "KROVOVI_TEAM_ID is not set. Copy tools/local-signing.cfg.example to tools/local-signing.cfg and fill it in."

# --- 2. Pick paired physical iPhone -------------------------------------------
list_devices() {
	local tmp
	tmp="$(mktemp -d)"
	xcrun devicectl list devices -j "$tmp/devices.json" >/dev/null 2>&1 || true
	python3 -I - "$tmp/devices.json" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(0)
for d in data.get("result", {}).get("devices", []):
    hw, cp, dp = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("reality") != "physical":
        continue
    print(hw.get("udid", ""), cp.get("tunnelState", "unknown"), dp.get("name", "?"))
PY
	rm -rf "$tmp"
}

device_reachable() {
	local udid="$1"
	list_devices | grep -q "^$udid connected" && return 0
	xcrun devicectl device info details --device "$udid" --timeout 20 >/dev/null 2>&1 || return 1
	list_devices | grep -q "^$udid connected"
}

case "$DEVICE_CHOICE" in
	primary) CANDIDATES=("${KROVOVI_DEVICE_PRIMARY:-}" "${KROVOVI_DEVICE_SECONDARY:-}") ;;
	secondary) CANDIDATES=("${KROVOVI_DEVICE_SECONDARY:-}") ;;
	*) CANDIDATES=("$DEVICE_CHOICE") ;;
esac

DEVICE=""
if [ "$DO_INSTALL" -eq 1 ]; then
	step "Select device"
	for udid in "${CANDIDATES[@]}"; do
		[ -n "$udid" ] || continue
		if device_reachable "$udid"; then
			DEVICE="$udid"
			break
		fi
		echo "    $udid not reachable (unlock it, connect the cable or join the same Wi-Fi)"
	done
	[ -n "$DEVICE" ] || die "no configured device is reachable. Paired devices:
$(list_devices)"
	echo "    using $(list_devices | grep "^$DEVICE " | cut -d' ' -f3-) ($DEVICE)"
	DESTINATION="platform=iOS,id=$DEVICE"
	DERIVED="$DERIVED_ROOT/$DEVICE"
else
	DESTINATION="generic/platform=iOS"
	DERIVED="$DERIVED_ROOT/generic"
fi

# --- 3. Build -----------------------------------------------------------------
step "xcodebuild $XC_CONFIG ($DESTINATION)"
BUILD_LOG="$(mktemp -t krovovi-ios-proto-build.XXXXXX)"
if ! xcodebuild \
	-project "$XCODEPROJ" \
	-scheme KrovoviProto \
	-configuration "$XC_CONFIG" \
	-destination "$DESTINATION" \
	-derivedDataPath "$DERIVED" \
	-allowProvisioningUpdates \
	build >"$BUILD_LOG" 2>&1; then
	grep -E "error:|BUILD FAILED" "$BUILD_LOG" | head -20 >&2
	die "xcodebuild failed (full log: $BUILD_LOG)"
fi
rm -f "$BUILD_LOG"

APP="$DERIVED/Build/Products/$XC_CONFIG-iphoneos/KrovoviProto.app"
[ -d "$APP" ] || die "built app not found at $APP"
codesign --verify --strict "$APP" || die "codesign verification failed for $APP"
echo "    built $APP ($(du -sh "$APP" | cut -f1))"

[ "$DO_INSTALL" -eq 1 ] || exit 0

# --- 4. Install and launch alongside existing KROVOVI builds ------------------
step "Install side-by-side ($BUNDLE_ID) on $DEVICE"
xcrun devicectl device install app --device "$DEVICE" "$APP" >/dev/null \
	|| die "install failed (is Developer Mode on and the developer certificate trusted on the device?)"

step "Launch $BUNDLE_ID ('$DISPLAY_NAME')"
if [ "$CONSOLE" -eq 1 ]; then
	exec xcrun devicectl device process launch --device "$DEVICE" --terminate-existing --console "$BUNDLE_ID"
fi
xcrun devicectl device process launch --device "$DEVICE" --terminate-existing "$BUNDLE_ID" >/dev/null \
	|| die "launch failed (unlock the device and run with --no-export)"
echo "Launched '$DISPLAY_NAME' ($BUNDLE_ID) on $DEVICE alongside existing builds."
