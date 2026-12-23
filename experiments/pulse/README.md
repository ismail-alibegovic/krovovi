# KROVOVI • Endless Escape

One isolated Godot experiment on `experiment/escape-pulse`. [Playtest review, numbers and Journey proposals](REVIEW.md).

Hold the screen or Space and release to jump. Begin with a short press. A second hold can start during flight. Releasing it before touchdown queues exactly one jump. A cancelled touch clears it. On a fork, hold on the left half for two broad roofs or the right half for one narrow tower. On keyboard choose with Left or Right before pressing Space. P pauses. After a fall, tap anywhere to restart.

## Run

The parent project stays on its original main scene. This directory has a `.gdignore` so the parent editor and export ignore the experiment. From the repository root, with Python 3 and Godot on PATH, run the following commands.

```sh
python3 experiments/pulse/stage.py
P="$PWD/builds/tmp/pulse"
godot --headless --path "$P/game" --import
godot --path "$P/game"
```

The separate Godot download already contains the staged `game` directory. Open its `project.godot` and press F5. The standalone Web download runs from any static server. From inside the unzipped Web folder use `python3 -m http.server 8090 --bind 127.0.0.1` and visit [localhost](http://127.0.0.1:8090/).

## Rebuild exports

The installed engine and matching templates were Godot 4.7.2 stable. Only the staged configuration lowers the repo's 4.8 feature tag to 4.7. All original scripts and art are consumed unmodified. The stage contains no production save singleton, network client, shop, ad or purchase loader. Settings are read-only defaults. Best distance lasts for the session.

```sh
godot --headless --path "$P/game" --export-release Web "$P/web/index.html"
godot --headless --path "$P/game" --export-release "iOS Pulse" "$P/ios/Pulse.xcodeproj"
```

The iOS download is the unsigned Xcode project with its game pack and frameworks. Extract the entire archive together. On macOS open `Pulse.xcodeproj`, verify the signing team and provisioning for `com.ismailalibegovic.krovovi.pulse`, and build the Pulse scheme. The display name is Krovovi Pulse, version 2.1.0, build 18. No installation or deployment script runs. The original app and build 17 use other bundle IDs.

## Reproduce checks and footage

```sh
godot --headless --path "$P/game" --fixed-fps 60 res://tests/checks.tscn
for fps in 30 60 120
do
  godot --headless --path "$P/game" --fixed-fps "$fps" res://tests/play.tscn -- --fps="$fps"
done
godot --path "$P/game" --rendering-driver opengl3 --fixed-fps 30 --write-movie "$P/pulse.avi" res://tests/play.tscn -- --fps=30
ffmpeg -i "$P/pulse.avi" -t 67 -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -movflags +faststart "$P/automated.mp4"
```

Use a display or Xvfb for Movie Maker. The driver sends touch events through the standard input controller, targets holds from geometry, introduces timing errors, waits out a collapse, deliberately overshoots and taps to retry. It uses fixed simulation time. Both test scenes are excluded from the Web and iOS packs.
