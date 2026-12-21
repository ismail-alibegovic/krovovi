#!/usr/bin/env bash
# Export KROVOVI from Godot, build the generated Xcode project and run it on a
# physical iPhone. Godot is the single source of truth: builds/ios/ is
# regenerated from the "iOS" export preset on every run and never edited by hand.
#
#   tools/ios_deploy.sh                    # export, build, install, launch (primary device)
#   tools/ios_deploy.sh --device secondary # use KROVOVI_DEVICE_SECONDARY
#   tools/ios_deploy.sh --device <UDID>    # any paired device
#   tools/ios_deploy.sh --export-only      # regenerate builds/ios and patch signing only
#   tools/ios_deploy.sh --no-export        # rebuild/reinstall the current builds/ios
#   tools/ios_deploy.sh --build-only       # export + build, no install/launch
#   tools/ios_deploy.sh --console          # launch attached and stream the app's stdout
#   tools/ios_deploy.sh --release          # Godot --export-release + Xcode Release config
#
# Machine-specific values come from tools/local-signing.cfg (gitignored); see
# tools/local-signing.cfg.example.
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

PROJECT_DIR="$ROOT/builds/ios"
XCODEPROJ="$PROJECT_DIR/Krovovi.xcodeproj"
# DerivedData lives beside (not inside) the regenerated project so a fresh
# export does not throw away incremental build state. It is kept per device:
# Xcode thins Assets.car for the destination's device model, and reusing one
# product folder across models leaves a stale code signature on Assets.car.
DERIVED_ROOT="$ROOT/builds/ios-derived"
BUNDLE_ID="$(sed -n 's/^application\/bundle_identifier="\(.*\)"/\1/p' export_presets.cfg | head -n 1)"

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
		-h|--help) sed -n '2,16p' "$0"; exit 0 ;;
		*) echo "error: unknown option $1" >&2; exit 2 ;;
	esac
	shift
done

die() { echo "error: $*" >&2; exit 1; }
step() { echo "==> $*"; }

[ -n "${KROVOVI_TEAM_ID:-}" ] || die "KROVOVI_TEAM_ID is not set. Copy tools/local-signing.cfg.example to tools/local-signing.cfg and fill it in."
[ -n "$BUNDLE_ID" ] || die "could not read the iOS bundle identifier from export_presets.cfg"

# --- 1. Export from Godot -----------------------------------------------------
if [ "$DO_EXPORT" -eq 1 ]; then
	[ -n "$GODOT_BIN" ] && [ -x "$GODOT_BIN" ] || die "Godot binary not found. Set GODOT_BIN."
	step "Import (refresh .godot cache)"
	"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || die "Godot import failed"

	step "Godot $GODOT_EXPORT iOS -> builds/ios (clean regenerate)"
	rm -rf "$PROJECT_DIR"
	mkdir -p "$PROJECT_DIR"
	EXPORT_LOG="$(mktemp -t krovovi-ios-export)"
	if ! "$GODOT_BIN" --headless --path . "$GODOT_EXPORT" iOS "$XCODEPROJ" >"$EXPORT_LOG" 2>&1; then
		grep -E "ERROR|error" "$EXPORT_LOG" | head -20 >&2
		die "Godot iOS export failed (full log: $EXPORT_LOG)"
	fi
	[ -f "$XCODEPROJ/project.pbxproj" ] && [ -f "$PROJECT_DIR/Krovovi.pck" ] \
		|| die "export finished but builds/ios is incomplete (log: $EXPORT_LOG)"
	rm -f "$EXPORT_LOG"

	step "Post-export: Files app card sharing (tools/enable_ios_card_files.py)"
	python3 -I "$ROOT/tools/enable_ios_card_files.py" "$XCODEPROJ"

	# The preset carries the owner's distribution team. For local development
	# the disposable generated project is re-pointed at the local team so both
	# xcodebuild and the Xcode IDE sign with an account that exists on this Mac.
	step "Post-export: local signing team $KROVOVI_TEAM_ID"
	sed -i '' -E "s/DEVELOPMENT_TEAM = [A-Z0-9]+;/DEVELOPMENT_TEAM = $KROVOVI_TEAM_ID;/g" "$XCODEPROJ/project.pbxproj"
	grep -q "DEVELOPMENT_TEAM = $KROVOVI_TEAM_ID;" "$XCODEPROJ/project.pbxproj" \
		|| die "could not set DEVELOPMENT_TEAM in the generated project"

	# Pressing Run in Xcode re-exports Krovovi.pck from Godot source first, so
	# the Xcode Run button always installs the current game code and assets.
	step "Post-export: Xcode scheme pre-action (tools/refresh_ios_pack.sh)"
	python3 -I - "$XCODEPROJ/xcshareddata/xcschemes/Krovovi.xcscheme" <<'PY' || die "could not add the pack refresh pre-action to the Krovovi scheme"
import re, sys
from pathlib import Path
scheme = Path(sys.argv[1])
text = scheme.read_text()
if "refresh_ios_pack.sh" not in text:
    ref = re.search(r"<BuildableReference[\s\S]*?</BuildableReference>", text).group(0)
    pre = f"""
      <PreActions>
         <ExecutionAction
            ActionType = "Xcode.IDEStandardExecutionActionsCore.ExecutionActionType.ShellScriptAction">
            <ActionContent
               title = "Refresh Godot pack (Krovovi.pck)"
               scriptText = "&quot;${{PROJECT_DIR}}/../../tools/refresh_ios_pack.sh&quot;&#10;">
               <EnvironmentBuildable>
                  {ref}
               </EnvironmentBuildable>
            </ActionContent>
         </ExecutionAction>
      </PreActions>"""
    text, count = re.subn(r"(<BuildAction\b[^>]*>)", lambda m: m.group(1) + pre, text, count=1)
    if count != 1:
        sys.exit(1)
    scheme.write_text(text)
PY
else
	[ -f "$XCODEPROJ/project.pbxproj" ] || die "builds/ios does not exist; run without --no-export first"
fi

[ "$DO_BUILD" -eq 1 ] || { echo "Exported: $XCODEPROJ"; exit 0; }

# --- 2. Pick the device ---------------------------------------------------------
# Prints "<udid> <tunnelState> <name>" for every paired device.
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

# A paired device whose tunnel is idle (e.g. on Wi-Fi) is woken by a details
# query; returns success once devicectl can talk to it.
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

# --- 3. Build -------------------------------------------------------------------
step "xcodebuild $XC_CONFIG ($DESTINATION)"
BUILD_LOG="$(mktemp -t krovovi-ios-build)"
if ! xcodebuild \
	-project "$XCODEPROJ" \
	-scheme Krovovi \
	-configuration "$XC_CONFIG" \
	-destination "$DESTINATION" \
	-derivedDataPath "$DERIVED" \
	-allowProvisioningUpdates \
	build >"$BUILD_LOG" 2>&1; then
	grep -E "error:|BUILD FAILED" "$BUILD_LOG" | head -20 >&2
	die "xcodebuild failed (full log: $BUILD_LOG)"
fi
grep -E "warning:" "$BUILD_LOG" | sort -u | head -5 || true
rm -f "$BUILD_LOG"

APP="$DERIVED/Build/Products/$XC_CONFIG-iphoneos/Krovovi.app"
[ -d "$APP" ] || die "built app not found at $APP"
codesign --verify --strict "$APP" || die "codesign verification failed for $APP"
echo "    built $APP ($(du -sh "$APP" | cut -f1))"

[ "$DO_INSTALL" -eq 1 ] || exit 0

# --- 4. Install and launch ------------------------------------------------------
step "Install on $DEVICE"
xcrun devicectl device install app --device "$DEVICE" "$APP" >/dev/null \
	|| die "install failed (is Developer Mode on and the developer certificate trusted on the device?)"

step "Launch $BUNDLE_ID"
if [ "$CONSOLE" -eq 1 ]; then
	echo "    streaming the app's output; Ctrl-C to stop"
	exec xcrun devicectl device process launch --device "$DEVICE" --terminate-existing --console "$BUNDLE_ID"
fi
xcrun devicectl device process launch --device "$DEVICE" --terminate-existing "$BUNDLE_ID" >/dev/null \
	|| die "launch failed (if the device is locked, unlock it and run with --no-export)"
echo "Launched KROVOVI on $DEVICE."
