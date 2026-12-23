#!/usr/bin/env bash
# Run the KROVOVI automated suites and print their summaries.
#
#   tools/run_tests.sh            # unit tests + UI smoke + integration autopilot
#   tools/run_tests.sh --web      # also run the Playwright web end-to-end test
#   tools/run_tests.sh --shots    # also regenerate the 720x1280 screenshots
#
# Override the Godot binary with GODOT_BIN=/path/to/godot if needed.
# The web suite needs Node with Playwright and Chromium; see tools/webtest.
set -uo pipefail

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

# Headless Godot 4.8 prints harmless "Stack underflow!" shutdown noise; drop it.
# Exit leaks ("resources still in use", "ObjectDB instances") are no longer
# filtered: tests quit through tests/test_exit.gd, so any such line is real.
run_headless() {
	"$GODOT_BIN" --headless --path . "$@" 2>&1 \
		| grep -v -e "Stack underflow" -e "exit_function"
}

STATUS=0

# Refresh imports and the global class cache first: on a fresh clone (or after a
# new class_name script) a stale cache makes scenes fail to load and hang.
echo "==> Import"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || { echo "    import failed"; STATUS=1; }

echo "==> Unit tests"
UNIT_OUT="$(run_headless res://tests/test_runner.tscn | grep -E "^[0-9]+ tests, [0-9]+ passed" | tail -n 1)" || STATUS=1
echo "    $UNIT_OUT"
echo "$UNIT_OUT" | grep -q "0 failed" || STATUS=1

echo "==> UI smoke"
UI_OUT="$(run_headless res://tests/ui_smoke.tscn | grep -E "^UI_SMOKE:" | tail -n 1)" || STATUS=1
echo "    $UI_OUT"
echo "$UI_OUT" | grep -q "0 failed" || STATUS=1

echo "==> Integration autopilot (headless; takes a few minutes)"
INTEG_OUT="$(run_headless --fixed-fps 60 res://tests/autopilot.tscn -- --mode=integration)" || STATUS=1
echo "    $(echo "$INTEG_OUT" | grep -E "checks,|AUTOPILOT_DONE" | tr '\n' ' ')"
echo "$INTEG_OUT" | grep -q "failures=0" || { STATUS=1; echo "$INTEG_OUT" | grep -E "FAIL|SCRIPT ERROR" | head -20; }

echo "==> Endless seeded integration (fixed 60 FPS)"
ENDLESS_OUT="$(run_headless --fixed-fps 60 res://tests/endless_integration.tscn)" || STATUS=1
echo "$ENDLESS_OUT" | grep -E "ENDLESS_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$ENDLESS_OUT" | grep -E -q "ENDLESS_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Daily scene integration (fixed 60 FPS)"
CHALLENGE_OUT="$(run_headless --fixed-fps 60 res://tests/challenge_integration.tscn)" || STATUS=1
echo "$CHALLENGE_OUT" | grep -E "CHALLENGE_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$CHALLENGE_OUT" | grep -E -q "CHALLENGE_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Ranked replay parity"
RANKED_OUT="$(run_headless --fixed-fps 60 res://tests/ranked_integration.tscn)" || STATUS=1
echo "$RANKED_OUT" | grep -E "RANKED_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$RANKED_OUT" | grep -E -q "RANKED_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> All six cats: key poses through real jumps (fixed 60 FPS)"
CAT_OUT="$(run_headless --fixed-fps 60 res://tests/cat_integration.tscn)" || STATUS=1
echo "$CAT_OUT" | grep -E "CAT_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$CAT_OUT" | grep -E -q "CAT_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Charge timing through Game and input (controlled clock, deterministic)"
TIMING_OUT="$(run_headless --fixed-fps 60 res://tests/charge_timing.tscn)" || STATUS=1
echo "$TIMING_OUT" | grep -E "CHARGE_TIMING|SCRIPT ERROR|ERROR:"
echo "$TIMING_OUT" | grep -E -q "CHARGE_TIMING: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Charge clock under long frames and stalls (real wall clock)"
CLOCK_OUT="$(run_headless --fixed-fps 60 res://tests/charge_clock.tscn)" || STATUS=1
echo "$CLOCK_OUT" | grep -E "CHARGE_CLOCK|SCRIPT ERROR|ERROR:"
echo "$CLOCK_OUT" | grep -E -q "CHARGE_CLOCK: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Charge on the real engine loop with real input (no --fixed-fps)"
REALTIME_OUT="$(run_headless --max-fps 60 res://tests/charge_realtime.tscn)" || STATUS=1
echo "$REALTIME_OUT" | grep -E "CHARGE_REALTIME|SCRIPT ERROR|ERROR:"
echo "$REALTIME_OUT" | grep -E -q "CHARGE_REALTIME: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Web E2E probe: landing window agrees with the game (controlled clock)"
PROBE_OUT="$(run_headless --fixed-fps 60 res://tests/e2e_probe_check.tscn)" || STATUS=1
echo "$PROBE_OUT" | grep -E "E2E_PROBE_CHECK|SCRIPT ERROR|ERROR:"
echo "$PROBE_OUT" | grep -E -q "E2E_PROBE_CHECK: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Decor lifecycle and Endless streaming stability (fixed 60 FPS)"
DECOR_OUT="$(run_headless --fixed-fps 60 res://tests/decor_lifecycle.tscn)" || STATUS=1
echo "$DECOR_OUT" | grep -E "DECOR_LIFECYCLE|STREAM|FAIL|SCRIPT ERROR"
echo "$DECOR_OUT" | grep -E -q "DECOR_LIFECYCLE: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Monetization offline mock"
MONETIZATION_OUT="$(run_headless --fixed-fps 60 res://tests/monetization_qa.tscn)" || STATUS=1
echo "$MONETIZATION_OUT" | grep -E "MONETIZATION_QA|SCRIPT ERROR|ERROR:"
echo "$MONETIZATION_OUT" | grep -E -q "MONETIZATION_QA: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Ledge-grab Paw Save (fixed 60 FPS)"
LEDGE_OUT="$(run_headless --fixed-fps 60 res://tests/ledge_save_qa.tscn)" || STATUS=1
echo "$LEDGE_OUT" | grep -E "LEDGE_SAVE_QA|SCRIPT ERROR|ERROR:"
echo "$LEDGE_OUT" | grep -E -q "LEDGE_SAVE_QA: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> KROVOVI 2.0 Sarajevo puzzles integration (fixed 60 FPS)"
V2_OUT="$(run_headless --fixed-fps 60 res://tests/v2_integration.tscn)" || STATUS=1
echo "$V2_OUT" | grep -E "V2_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$V2_OUT" | grep -E -q "V2_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

echo "==> Endless Mode — Rooftop Escape integration (Flow & Rush, fixed 60 FPS)"
ESC_OUT="$(run_headless --fixed-fps 60 res://tests/escape_integration.tscn)" || STATUS=1
echo "$ESC_OUT" | grep -E "ESCAPE_INTEGRATION|SCRIPT ERROR|ERROR:"
echo "$ESC_OUT" | grep -E -q "ESCAPE_INTEGRATION: [0-9]+ checks, 0 failed" || STATUS=1

for arg in "$@"; do
	case "$arg" in
		--shots)
			echo "==> Screenshot suite (windowed 720x1280)"
			"$GODOT_BIN" --path . --resolution 720x1280 --position 40,20 res://tests/autopilot.tscn -- --mode=shots 2>&1 \
				| grep -E "screenshot |touch auto|AUTOPILOT_DONE|SCRIPT ERROR" || true
			;;
		--web)
			echo "==> Web end-to-end (Playwright + Chromium)"
			if [ ! -f builds/web/index.html ]; then
				echo "    builds/web/index.html missing - run tools/build_web.sh first" >&2
				STATUS=1
			else
				NODE_BIN="$(command -v node || true)"
				if [ -n "${NODE_BIN_OVERRIDE:-}" ]; then NODE_BIN="$NODE_BIN_OVERRIDE"; fi
				if [ -z "$NODE_BIN" ]; then
					echo "    node not found; skipping web suite" >&2
					STATUS=1
				else
					NODE_PATH="${NODE_PATH:-$HOME/Documents/tools/webtest/node_modules}" "$NODE_BIN" tools/webtest/web_test.js > /tmp/krovovi_web_test.log 2>&1
					WEB_STATUS=$?
					grep -E "FAIL|FATAL|checks," /tmp/krovovi_web_test.log | tail -n 10
					echo "    report: tests/reports/web_test_report.txt"
					[ "$WEB_STATUS" -eq 0 ] || STATUS=1
				fi
			fi
			;;
	esac
done

if [ "$STATUS" -eq 0 ]; then
	echo "All requested suites passed."
else
	echo "One or more suites failed." >&2
fi
exit "$STATUS"
