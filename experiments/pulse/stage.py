"""Build a throwaway Godot project containing only the Escape experiment."""
from pathlib import Path
from shutil import copy2, copytree
import json
import re

src = Path(__file__).resolve().parent
root = src.parents[1]
out = root / "builds/tmp/pulse"
stage = out / "game"
for folder in ("web", "ios", "game"):
    (out / folder).mkdir(exist_ok=True, parents=True)

for folder in ("assets/art/poses/midnight", "assets/audio", "assets/fonts",
               "assets/ui/icons", "resources/rooftops"):
    copytree(root / folder, stage / folder, dirs_exist_ok=True)
for name in ("assets/art/skylines/sarajevo_near.png", "assets/art/skylines/sarajevo_far.png",
             "assets/ui/icon_1024.png", "assets/ui/splash.png",
             "scripts/gameplay/street_floor.gdshader", "scripts/gameplay/sky_fade.gdshader"):
    (stage / name).parent.mkdir(exist_ok=True, parents=True)
    copy2(root / name, stage / name)
modules = {
    "gameplay": "backdrop city_skyline sarajevo_horizon cat cat_shadow charge_timer draw_batch endless_course feedback_fx input_controller jump_calculator jump_tuning landing_evaluator rooftop rooftop_def rooftop_geometry rooftop_motion",
    "escape": "escape_rules roof_instability",
    "utilities": "iso palette",
    "ui": "typography ui_tokens",
    "systems": "audio_manager",
    "world": "cat_art", "meta": "collection_catalog", "journey": "journey_atmosphere",
}
for folder, names in modules.items():
    path = Path("scripts") / folder
    (stage / path).mkdir(exist_ok=True, parents=True)
    for name in names.split():
        copy2(root / path / (name + ".gd"), stage / path)
for file in src.iterdir():
    if file.suffix in (".gd", ".tscn"):
        copy2(file, stage)
copytree(src / "tests", stage / "tests", dirs_exist_ok=True)

project = (root / "project.godot").read_text().split("[editor_plugins]")[0]
project = project.replace('config/name="KROVOVI"', 'config/name="Krovovi Pulse"')
project = project.replace('res://scenes/main/main.tscn', 'res://pulse.tscn')
project = project.replace('"4.8"', '"4.7"').replace('"2.0.0"', '"2.1.0"')
project = re.sub(r'(?s)\[autoload\].*?\[display\]', '''[autoload]
Save="*res://settings.gd"
Audio="*res://scripts/systems/audio_manager.gd"

[display]''', project)
(stage / "project.godot").write_text(project)
presets = (root / "export_presets.cfg").read_text()
web = presets.split("[preset.1]")[0].replace("builds/web/", "../web/")
web = web.replace("html/canvas_resize_policy=2", "html/canvas_resize_policy=0")
web = web.replace('html/head_include=""', 'html/head_include=' + json.dumps((src / "portrait.html").read_text()))
ios = ("[preset.3]" + presets.split("[preset.3]")[1]).replace("preset.3", "preset.1")
ios = re.sub(r'export_path=.*', 'export_path="../ios/Pulse.xcodeproj"', ios)
ios = ios.replace('iOS Proto', 'iOS Pulse').replace('.krovovi.escape"', '.krovovi.pulse"')
ios = ios.replace('"17"', '"18"').replace('"2.1.0-proto"', '"2.1.0"')
presets = re.sub(r'^include_filter=.*', 'include_filter="assets/fonts/*.txt"', web+ios, flags=re.M)
(stage / "export_presets.cfg").write_text(presets)
print(stage)
