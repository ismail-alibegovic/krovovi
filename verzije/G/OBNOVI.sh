#!/bin/sh
set -eu
cd "$(dirname "$0")"
G="${GODOT_BIN:-godot}"
W="$PWD"
export G W
mkdir -p web
sh rebuild.sh
