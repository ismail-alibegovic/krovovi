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

## Engine and tools (not distributed with the game)

| Tool | Version used | Licence | Role |
|---|---|---|---|
| Godot Engine | 4.8 stable | MIT | Runtime, editor, web export template |
| Python | 3.x | PSF | Test/asset scripts |
| numpy | – | BSD-3-Clause | Audio synthesis |
| ffmpeg | 9.0.2 | LGPL/GPL (tool only) | OGG encoding of the music loop |
| Pillow (PIL) | 11.3.0 | HPND | Icon/splash/image sizing utilities |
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
