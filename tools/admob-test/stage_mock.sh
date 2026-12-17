#!/usr/bin/env bash
# COPY ONLY. Native mock builds use a different package ID to preserve existing saves.
set -euo pipefail
source_dir="$(cd "$(dirname "$0")/../.." && pwd)"
dest=${1:?Pass a new disposable directory}
[[ ! -e "$dest" ]] || { echo 'Destination must be new'; exit 2; }
mkdir -p "$dest"
tar -C "$source_dir" --exclude='./.git' --exclude='./.godot' --exclude='./addons' --exclude='./node_modules' --exclude='./tools/backend/node_modules' --exclude='./builds' --exclude='./krovovi-online.cfg' -cf - . | tar -C "$dest" -xf -
python3 - "$dest" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
(p/'krovovi-monetization-qa.cfg').write_text('[qa]\nprovider="mock"\nscenario="reward"\nseed=77\n')
export=p/'export_presets.cfg'
s=export.read_text().replace('assets/fonts/*.txt, krovovi-online.cfg','assets/fonts/*.txt, krovovi-monetization-qa.cfg')
s=s.replace('com.ismailalibegovic.krovovi','com.ismailalibegovic.krovovi.m5test').replace('package/name="Krovovi"','package/name="Krovovi M5 Mock"').replace('permissions/internet=true','permissions/internet=false')
export.write_text(s)
PY
