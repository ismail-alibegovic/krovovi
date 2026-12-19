#!/usr/bin/env bash
# Export the KROVOVI Android APK from Godot (the "Android Local" preset) and
# verify it. Like builds/ios/, builds/android/ is a disposable, gitignored output.
#
#   tools/android_export.sh            # debug APK, signed with the Godot debug keystore
#   tools/android_export.sh --release  # release APK; needs KROVOVI_ANDROID_RELEASE_* in tools/local-signing.cfg
#   tools/android_export.sh --install  # also adb install + launch on a connected Android device
#
# Prerequisites (Godot editor settings, export/android/*): java_sdk_path (JDK 17),
# android_sdk_path (with build-tools and platform-tools) and debug_keystore.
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

GODOT_EXPORT="--export-debug"
INSTALL=0
while [ $# -gt 0 ]; do
	case "$1" in
		--release) GODOT_EXPORT="--export-release" ;;
		--install) INSTALL=1 ;;
		-h|--help) sed -n '2,10p' "$0"; exit 0 ;;
		*) echo "error: unknown option $1" >&2; exit 2 ;;
	esac
	shift
done

die() { echo "error: $*" >&2; exit 1; }
step() { echo "==> $*"; }

[ -n "$GODOT_BIN" ] && [ -x "$GODOT_BIN" ] || die "Godot binary not found. Set GODOT_BIN."

# --- Preflight: the Android toolchain Godot is configured to use ---------------
GODOT_VERSION="$("$GODOT_BIN" --version | sed -E 's/^([0-9]+\.[0-9]+).*/\1/')"
EDITOR_SETTINGS="$HOME/Library/Application Support/Godot/editor_settings-$GODOT_VERSION.tres"
setting() { sed -n "s|^export/android/$1 = \"\(.*\)\"|\1|p" "$EDITOR_SETTINGS" 2>/dev/null | head -n 1; }
JAVA_SDK="$(setting java_sdk_path)"
ANDROID_SDK="$(setting android_sdk_path)"
DEBUG_KEYSTORE="$(setting debug_keystore)"

step "Preflight (Godot $GODOT_VERSION editor settings)"
MISSING=0
check() { if [ -e "$2" ]; then echo "    ok       $1: $2"; else echo "    MISSING  $1: ${2:-<not set>}"; MISSING=1; fi; }
check "JDK 17 (java_sdk_path)" "$JAVA_SDK/bin/java"
check "Android SDK (android_sdk_path)" "$ANDROID_SDK"
check "debug keystore (debug_keystore)" "$DEBUG_KEYSTORE"
if [ "$GODOT_EXPORT" = "--export-release" ]; then
	check "release keystore (KROVOVI_ANDROID_RELEASE_KEYSTORE)" "${KROVOVI_ANDROID_RELEASE_KEYSTORE:-}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${KROVOVI_ANDROID_RELEASE_KEYSTORE:-}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${KROVOVI_ANDROID_RELEASE_USER:-}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${KROVOVI_ANDROID_RELEASE_PASSWORD:-}"
fi
[ "$MISSING" -eq 0 ] || die "Android toolchain incomplete. Install the missing items or fix the paths in Godot > Editor Settings > Export > Android."

# apksigner/adb need a JVM; use the JDK Godot is configured with, for this
# process only (no system-wide Java is required).
export JAVA_HOME="$JAVA_SDK"
export PATH="$JAVA_SDK/bin:$PATH"

BUILD_TOOLS="$(ls -d "$ANDROID_SDK"/build-tools/* 2>/dev/null | sort -V | tail -n 1 || true)"
ADB="$ANDROID_SDK/platform-tools/adb"

# --- Export ------------------------------------------------------------------------
APK="$ROOT/builds/android/Krovovi.apk"
mkdir -p "$(dirname "$APK")"
rm -f "$APK"

step "Import (refresh .godot cache)"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || die "Godot import failed"

step "Godot $GODOT_EXPORT \"Android Local\" -> builds/android/Krovovi.apk"
EXPORT_LOG="$(mktemp -t krovovi-android-export)"
if ! "$GODOT_BIN" --headless --path . "$GODOT_EXPORT" "Android Local" "$APK" >"$EXPORT_LOG" 2>&1 || [ ! -f "$APK" ]; then
	grep -E "ERROR|error" "$EXPORT_LOG" | head -20 >&2
	die "Godot Android export failed (full log: $EXPORT_LOG)"
fi
rm -f "$EXPORT_LOG"
echo "    $(du -h "$APK" | cut -f1) $APK"

# --- Verify ------------------------------------------------------------------------
if [ -n "$BUILD_TOOLS" ]; then
	step "Verify signature and manifest ($(basename "$BUILD_TOOLS"))"
	"$BUILD_TOOLS/apksigner" verify --verbose "$APK" | grep -E "Verified using v[23]|Number of signers" | sed 's/^/    /'
	"$BUILD_TOOLS/aapt" dump badging "$APK" | grep -E "^package:|^sdkVersion|^targetSdkVersion|^uses-permission|^native-code" | sed 's/^/    /'
	if unzip -l "$APK" | grep -q "krovovi-.*\.cfg"; then
		die "APK contains a local krovovi-*.cfg; it must not ship"
	fi
else
	echo "    (no build-tools in $ANDROID_SDK; skipped apksigner/aapt verification)"
fi

# --- Optional install --------------------------------------------------------------
if [ "$INSTALL" -eq 1 ]; then
	[ -x "$ADB" ] || die "adb not found at $ADB"
	PACKAGE="$(sed -n 's/^package\/unique_name="\(.*\)"/\1/p' export_presets.cfg | head -n 1)"
	step "adb install + launch $PACKAGE"
	"$ADB" install -r "$APK"
	"$ADB" shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1 >/dev/null
fi
echo "Android export OK."
