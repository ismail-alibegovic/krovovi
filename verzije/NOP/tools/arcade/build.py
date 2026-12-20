"""Build the offline playtest using a temporary Godot project."""
import base64
import gzip
import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GODOT = os.environ.get("GODOT_BIN", "godot")


def b64(data):
    return base64.b64encode(data).decode("ascii")


def bundle(web):
    # Godot 4.8's loader normally fetches the pack and WASM over HTTP.
    # Fail on incompatible templates instead of producing a broken file.
    shell = (web / "index.html").read_text()
    config = json.loads(re.search(r"const GODOT_CONFIG = (.*?);", shell)[1])
    config.update(canvasResizePolicy=0, persistentPaths=[], focusCanvas=True)
    js = (web / "index.js").read_text()
    replacements = {"return fetch(file).then(function (response) {":
                    "return getLocal(file).then(function (response) {"}
    # file:// cannot query service worker registrations.
    guard = 'if("serviceWorker"in navigator){try{const cb=GodotRuntime.get_func(p_update_cb);'
    js = js.replace(guard, guard.replace('if(', 'if(location.protocol!=="file:"&&'))
    audio = {}
    for name in ["audio.worklet.js", "audio.position.worklet.js"]:
        replacements["return `${loadPath}." + name + "`;"] = f'return audioFiles["{name}"];'
        audio[name] = (web / ("index." + name)).read_text()
    for key, value in replacements.items():
        if key not in js:
            raise ValueError("Use the Godot 4.8 Web export template")
        js = js.replace(key, value)
    files = {name: b64(gzip.compress((web / name).read_bytes(), compresslevel=3, mtime=0))
             for name in ["index.wasm", "index.pck"]}
    fonts = ROOT / "assets/fonts"
    data = {
        "ICON": b64((web / "index.icon.png").read_bytes()),
        "FACE": b64((fonts / "Fraunces-Variable.ttf").read_bytes()),
        "UI": b64((fonts / "Poppins-Regular.ttf").read_bytes()),
        "CONFIG": json.dumps(config), "AUDIO": json.dumps(audio),
        "BUNDLE": json.dumps(files), "GODOT": js.replace("</script", r"<\/script"),
    }
    page = (HERE / "page.html").read_text()
    for key, value in data.items():
        page = page.replace("@@" + key + "@@", value)
    notices = [HERE / "Godot.txt", *sorted(fonts.glob("*-OFL.txt"))]
    text = "\n\n".join(p.name + "\n" + p.read_text() for p in notices)
    return page.replace("</body>", '<template id="licenses"><pre>' +
                        html.escape(text) + "</pre></template></body>")


def build(output):
    with tempfile.TemporaryDirectory() as folder:
        tree = Path(folder) / "project"
        web = Path(folder) / "web"
        web.mkdir()
        tree.mkdir()
        for name in ["scenes", "scripts", "localization", "assets", "resources", "addons"]:
            shutil.copytree(ROOT / name, tree / name, ignore=shutil.ignore_patterns(".DS_Store"))
        shutil.copy(ROOT / "export_presets.cfg", tree)
        config = (ROOT / "project.godot").read_text()
        config = re.sub(r"(?m)^run/main_scene=.*$", 'run/main_scene="res://scenes/arcade.tscn"', config)
        config = re.sub(r"(?m)^config/name=.*$", 'config/name="Krovovi NOP"', config)
        (tree / "project.godot").write_text(config)
        subprocess.run([GODOT, "--headless", "--import"], cwd=tree, check=True)
        subprocess.run([GODOT, "--headless", "--export-release", "Web", web / "index.html"],
                       cwd=tree, check=True)
        output.parent.mkdir(exist_ok=True, parents=True)
        output.write_text(bundle(web), encoding="utf-8")
        print(output)


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "builds/tmp/KROVOVI-NOP.html")
