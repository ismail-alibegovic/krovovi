#!/usr/bin/env bash
# Records real rendered gameplay footage (Escape Flow 60-90s, Escape Rush 60-90s,
# and complete playthroughs of all 5 Sarajevo Rooftop Puzzles) plus visual QA stills.
# Requires: Godot 4.x (GODOT_BIN), xvfb-run, ffmpeg.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT_BIN:-godot}"
OUT_VID="${OUT_VID:-$ROOT/docs/recordings/escape_puzzles}"
OUT_IMG="${OUT_IMG:-$ROOT/docs/screenshots/escape_puzzles}"
TMP_DIR="/tmp/krovovi_avi_$$"
mkdir -p "$OUT_VID" "$OUT_IMG" "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT

record_one() {
	local scenario="$1"
	local mp4_name="$2"
	local fps="$3"
	local frames="$4"
	local avi="$TMP_DIR/${scenario}.avi"
	local mp4="$OUT_VID/${mp4_name}.mp4"
	echo "==> Recording $scenario ($frames frames @ ${fps} FPS -> $mp4_name.mp4)"
	xvfb-run -a "$GODOT" --path "$ROOT" --rendering-driver opengl3 \
		--fixed-fps "$fps" --quit-after "$frames" \
		--write-movie "$avi" res://tests/visual/record_gameplay.tscn \
		-- --scenario="$scenario" --fps="$fps" --stills="$OUT_IMG"
	ffmpeg -y -loglevel error -i "$avi" \
		-c:v libx264 -pix_fmt yuv420p -crf 23 -preset veryfast \
		-c:a aac -b:a 96k -movflags +faststart "$mp4"
	rm -f "$avi"
	local dur sz
	dur="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$mp4")"
	sz="$(ls -lh "$mp4" | awk '{print $5}')"
	echo "    OK $mp4_name.mp4 (${dur}s, ${sz})"
}

GROUP="${1:-all}"
case "$GROUP" in
	escape_flow)
		record_one escape_flow escape_flow_gameplay 20 1362
		;;
	escape_rush)
		record_one escape_rush escape_rush_gameplay 20 1364
		;;
	puzzle_01) record_one puzzle_01 puzzle_01_first_crossing 24 561 ;;
	puzzle_02) record_one puzzle_02 puzzle_02_the_hidden_charm 24 498 ;;
	puzzle_03) record_one puzzle_03 puzzle_03_above_the_mahala 24 698 ;;
	puzzle_04) record_one puzzle_04 puzzle_04_the_missing_pieces 24 563 ;;
	puzzle_05) record_one puzzle_05 puzzle_05_light_of_bascarsija 24 631 ;;
	puzzles_345)
		record_one puzzle_03 puzzle_03_above_the_mahala 24 698
		record_one puzzle_04 puzzle_04_the_missing_pieces 24 563
		record_one puzzle_05 puzzle_05_light_of_bascarsija 24 631
		;;
	all)
		record_one escape_flow escape_flow_gameplay 20 1362
		record_one escape_rush escape_rush_gameplay 20 1364
		record_one puzzle_01 puzzle_01_first_crossing 24 561
		record_one puzzle_02 puzzle_02_the_hidden_charm 24 498
		record_one puzzle_03 puzzle_03_above_the_mahala 24 698
		record_one puzzle_04 puzzle_04_the_missing_pieces 24 563
		record_one puzzle_05 puzzle_05_light_of_bascarsija 24 631
		;;
	*)
		echo "Usage: $0 [all|escape_flow|escape_rush|puzzle_01..05|puzzles_345]" >&2
		exit 2
		;;
esac
