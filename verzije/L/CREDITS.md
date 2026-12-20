# Credits and licences

## Original work

Everything below was made specifically for KROVOVI and has no third-party
source material:

- **Game design, code and tuning** – all GDScript in `scripts/`, `resources/`
  and `tests/` (MIT-style: use it, remix it, ship it).
- **Artwork** – the black cat, rooftops, old-town skyline, dusk backdrop,
  particles, UI cards, buttons, icons, splash image and the app icon are drawn
  procedurally in GDScript or generated as SVG/PNG for this project
  (`assets/ui/`). No stock images, no AI image generators, no traced references.
- **City skylines (Istanbul, Paris)** – `assets/art/skylines/*.png` are 2D
  sprites rendered from original, stylised 3D scenes modelled from primitives
  by `tools/art/skylines.py` in Blender (bpy 5.3.1, Cycles CPU, orthographic
  camera) and graded into the game palette by `tools/art/skyline_grade.py`
  (Pillow). Fixed seeds; no external models, textures or reference images.
  Regenerate with `python-with-bpy tools/art/skylines.py` (or
  `blender -b -P tools/art/skylines.py`). The landmarks are generic
  silhouettes (domed mosques, a round stone tower, a lattice tower, a ribbed
  dome, a hilltop basilica), not copies of drawings or photographs.
- **Sarajevo skyline (1.0-rc1)** – `assets/art/skylines/sarajevo_{far,near}.png`
  come from the same Blender pipeline (`build_sarajevo` in
  `tools/art/skylines.py`). It renders an original mountain ridge with a
  mast, slope lights, mahala houses on the hillsides, a domed mosque with
  minarets, a square clock tower, a twin-towered church and poplars, all as
  generic silhouettes modelled from primitives with fixed seeds.
- **Calico, tabby and Siamese key poses (1.0-rc1)** –
  `assets/art/poses/{luna,milo,sultan}/` are derived from the approved
  painted ginger poses in this repo by `tools/art/cat_poses.py`. The script
  keeps each pose's shape and shading, maps the coat colours in Lab space
  from each cat's own in-game portrait, and paints the coat patterns (tabby
  stripes, Siamese points, calico patches, eyes, nose, ears) procedurally.
  No external images are used. The output is deterministic: rerunning the
  script gives byte-identical files.
- **Street floor and street life (1.0-rc1)** – the cobbled floor is a
  procedural shader (`scripts/gameplay/street_floor.gdshader`). Parks,
  terraces, market stalls, benches, planters and fountains on the open
  squares are drawn procedurally by the city grounds.
- **City streets (Istanbul, Paris)** – cobbles, setts, pavements, house
  bases, lamps, trees, fountains, benches, columns and café tables are drawn
  procedurally in `scripts/gameplay/istanbul_ground.gd` and
  `scripts/gameplay/paris_ground.gd`.
- **Sound effects** – 12 WAV files in `assets/audio/sfx/` synthesised from
  scratch with numpy by `tools/generate_audio.py` (charge loop, takeoff, air
  loop, landing, perfect, perfect combo, teeter, fall, new best, route complete,
  UI click, UI confirm).
- **Music** – "Dusk Theme" (`assets/audio/music/dusk_theme.ogg`), a 16-bar
  ambient loop at 72 BPM composed and rendered in the same script (encoded to
  OGG with ffmpeg). No samples, loops or melodies from other works.
- **Writing** – English and Bosnian/Croatian/Serbian UI strings in
  `localization/en.json` and `localization/bs.json`.

To regenerate the audio (requires Python 3 with numpy and `ffmpeg` on `PATH`):

```bash
python3 tools/generate_audio.py
```

## Fonts (SIL Open Font License 1.1)

The game bundles three typefaces under the SIL Open Font License, Version 1.1.
The OFL permits bundling and redistribution with software; the full licence
texts are next to the font files in `assets/fonts/`.

| Font | Files | Copyright | Source | Licence file |
|---|---|---|---|---|
| **Fraunces** (display / wordmark, headings) | `Fraunces-Variable.ttf` | Copyright 2018 The Fraunces Project Authors | https://github.com/undercasetype/Fraunces | `Fraunces-OFL.txt` |
| **Marcellus** (accents) | `Marcellus-Regular.ttf` | Copyright (c) 2012, Brian J. Bonislawsky DBA Astigmatic (AOETI) | Google Fonts | `Marcellus-OFL.txt` |
| **Poppins** (UI text) | `Poppins-Regular.ttf`, `Poppins-Medium.ttf`, `Poppins-SemiBold.ttf` | Copyright 2020 The Poppins Project Authors | https://github.com/itfoundry/Poppins | `Poppins-OFL.txt` |
| **Caveat** (handwriting in the Journey travel journal and postcards) | `Caveat-Variable.ttf` | Copyright 2014 The Caveat Project Authors | https://github.com/googlefonts/caveat | `Caveat-OFL.txt` |

## Engine and tools (not distributed with the game)

| Tool | Version used | Licence | Role |
|---|---|---|---|
| Godot Engine | 4.8 stable | MIT | Runtime, editor, web export template |
| Python | 3.x | PSF | Test/asset scripts |
| numpy | – | BSD-3-Clause | Audio synthesis |
| ffmpeg | 9.0.2 | LGPL/GPL (tool only) | OGG encoding of the music loop |
| Pillow (PIL) | 11.3.0 | HPND | Icon/splash/image sizing utilities, skyline grading |
| Blender (bpy module from PyPI) | 5.3.1 | GPL-3.0 (tool only; renders are our own work) | Rendering the Sarajevo/Istanbul/Paris skyline sprites |
| SciPy | 1.18.1 | BSD-3-Clause | Morphology for `tools/art/cat_poses.py` (tool only) |
| Node.js | v26 | MIT | Running the web test |
| Playwright | 1.66.0 | Apache-2.0 | Browser automation for the web test (dev dependency only, not shipped) |
| Chromium (Chrome for Testing) | 1255 | BSD-style | Headless browser used by the web test |

None of these tools are bundled with the game. The exported web build in
`builds/web/` contains only Godot's standard web runtime plus the game's own
packed data and fonts.

## No third-party game assets

There are no downloaded sprites, texture packs, tile sets, sound libraries,
music loops, code templates or add-ons in this repository. The player's save
file, test reports and screenshots are generated locally by the game and its
test suites.
