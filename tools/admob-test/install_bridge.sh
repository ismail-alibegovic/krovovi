#!/usr/bin/env bash
# Stages scripts for an explicitly supplied, disposable test checkout. This
# does not enable an addon, configure an account, or open an ad network.
set -euo pipefail
project=${1:?Pass a disposable KROVOVI test checkout}
archive=${2:?Pass upstream poing-godot-admob-v5.1.0.zip}
base="$(cd "$(dirname "$0")" && pwd)"
[[ -f "$project/project.godot" && ! -e "$project/addons/admob" && ! -e "$project/addons/krovovi_admob_test" ]]
read -r digest _ < <(sha256sum "$archive")
[[ "$digest" == "8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f" ]]
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
unzip -q "$archive" -d "$temp"
mkdir -p "$project/addons/krovovi_admob_test"
cp -a "$temp/poing-godot-admob/addons/admob" "$project/addons/"
cp "$base/driver.gd.template" "$project/addons/krovovi_admob_test/driver.gd"
