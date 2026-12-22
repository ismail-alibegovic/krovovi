# Journey Mode

A cat travels the rooftops of Sarajevo, Istanbul and Paris: **60 handcrafted
levels, 20 per city**, each with its own route, objectives, atmosphere and
journal memory. Sarajevo is the opening chapter, Istanbul follows across the
Bosphorus and Paris closes the journey under the Eiffel Tower. Every chapter
ends with a letter and a collectible postcard.

## How it fits the existing game

Journey reuses everything that makes a run. Only the route data is new.

| Piece | Reused as is | Journey-specific |
|---|---|---|
| Route geometry | `RouteDef`, `RouteStep`, `RooftopDef`, `RouteManager` | Each level holds its own `RouteDef` |
| Jumping, landing, camera, scoring | `Game`, `JumpTuning`, `LandingEvaluator`, `CameraRig`, `ScoreManager` | Nothing. The tuning is untouched. |
| City look | `Rooftop.SarajevoFacade` (Sarajevo only), city ground, horizon, haze, painted skylines | Façade per step comes from level data; Istanbul and Paris roof façades come from `CollectionCatalog.dress_roof` |
| Saves | `ProgressionStore` (checksummed, two slots) | Optional `journey` section, see below |
| UI | `ModalOverlay`, `CardPanel`, `SoftButton`, `Typo`, `Pal`, `UiDraw` | Chapter screen, star card, journal, postcard |

`route_id` is `"journey"` and `Game.journey_level` is set by `Main`. Every
`Game` change is a branch on that id.

Classic and Bonus keep their ids, records and cloud sync. Their buttons moved
from the main menu to the chapter screen's **Classic routes** row. The main
menu's former Classic button opens Journey.

## Authoring a level

`resources/journey/<city>/level_NN.tres` is a `JourneyLevel`. It contains:

- `id`, `city`, `number` (1–20), `title_key` and `story_key`. Both keys live
  in `localization/en.json` and `localization/bs.json` as
  `journey.<city>.<NN>.title` / `.story`; the journal memory is
  `journal.memory.<city>_<NN>`.
- `route`: start roof plus jumps, written exactly like `resources/routes/*.tres`.
- `objectives`: three `JourneyObjective`s. Star 1 is always `COMPLETE`. The
  other kinds are `SCORE_AT_LEAST`, `PERFECTS_AT_LEAST` and
  `PERFECT_STREAK_AT_LEAST`. Each star needs a completed run.
- `facades`: one `Rooftop.SarajevoFacade` value per step (Sarajevo only; other
  cities use 0 and are painted by the city theme). Use 0 for the plain style.
  Each Sarajevo façade must sit on the rooftop design it was painted for:
  - Mahala: `terracotta_wide` or `garden`
  - Bazaar: `flat_chimney`
  - Townhouse: `townhouse`
  - Avlija: `terracotta_small`
  - Doksat: `skylight_hall`
- `intro_relief`: reuse Classic's gentler rim on the first two jumps. Only
  level 1 of each chapter enables it.
- `atmosphere`: a `JourneyAtmosphere` with the level's look. It sets the sky
  gradient, the sun or moon (height, size, colour), stars, clouds and birds,
  and a gentle `world_grade` tint over the rooftops, street and cat. It also
  sets the far-house haze and skyline tint, ambient motes (`NONE`, `DUST`,
  `FIREFLIES`, `SNOW`, `LEAVES`, `RAIN`), a horizon landmark (`NONE`,
  `MINARETS`, `SEBILJ`, `HAGIA`, `GALATA`, `EIFFEL`, `SACRE_COEUR`,
  `NOTRE_DAME`) and the marker on the last roof (`LANTERN` or `LETTER`). It is
  presentation only: Game applies it as a world modulate and a decorative
  marker, and Main applies the sky, scenery and ambience. Nothing reaches
  jump, landing, camera or score code.
- `milestone` / `reward_postcard`: every chapter has milestones at levels 5,
  10, 15 and 20; only the level 20 finale rewards its postcard
  (`sarajevo_letter`, `istanbul_letter`, `paris_letter`, all listed in
  `JourneyCatalog.POSTCARDS`).

Add the level to the city's `chapter.tres`. `tests/unit/test_journey.gd` then
validates it automatically:

- `RouteManager.validate`.
- Every jump simulated with the shipped `JumpCalculator` and
  `LandingEvaluator`. Each jump must be landable as a Perfect from the landing
  centre and from all four corners of the safe landing area.
- Each jump needs a real charge, not a tap.
- No two rooftops overlap.
- Façade pairings are correct.
- Star targets are attainable, and the score star needs more than a plain
  completion.

## The three chapters

Sarajevo levels 1–4 are the original handcrafted opening and stay as authored.
The rest of the Journey is generated deterministically by
`python3 tools/gen_journey.py`, which builds every route from the shipped
rooftop designs, validates it with the same geometry as the game and the unit
tests, and writes the `.tres` levels, chapter files, postcards and locale
strings. Run it with `--check` to validate all 60 levels and print a summary
without touching files. It never overwrites Sarajevo 1–4.

| City | Levels | Jump counts | Landmarks | Weather & mood |
|---|---|---|---|---|
| **Sarajevo** | 1–20 | 6, 8, 10, 12, 10, then 11–18, finale 10 | Minarets, Sebilj | Sun, dusk and moonlight; fireflies, dust and drifting leaves |
| **Istanbul** | 1–20 | 6, 8, 10, 12, 10, then 11–18, finale 10 | Hagia Sophia, Galata Tower | Bosphorus dawn to violet harbour; gulls, fireflies, leaves, rain |
| **Paris** | 1–20 | 6, 8, 10, 12, 10, then 11–18, finale 10 | Eiffel Tower, Sacré-Cœur, Notre-Dame | Grey zinc mornings to lamplit rain; leaves, snow, rain, fireflies |

Each chapter's 20 levels have unique `atmosphere.mood` ids across the whole
Journey. Levels 5, 10, 15 and 20 are milestones. The finale of each chapter is
a ten-jump walk that ends at a letter and awards that city's postcard:

- **Sarajevo**: level 5 **Lanterns over Baščaršija** (dusk bazaar lanterns),
  level 20 **A Letter from Sarajevo** (moon over the Sebilj, `farewell` mood).
- **Istanbul**: level 20 **A Letter from Istanbul** (moon over the domes and
  minarets).
- **Paris**: level 20 **A Letter from Paris** (moon over the tower and the
  Seine).

Opening chapter summary:

| # | Level | Jumps | ★2 | ★3 | Atmosphere |
|---|---|---|---|---|---|
| 1 | First Paws | 6 | 2 Perfect | Score 9 | Warm late afternoon, high soft sun, birds |
| 2 | Above the Mahala | 8 | 3 Perfect | Score 12 | Blue hour, every house a traditional façade, fireflies |
| 3 | Golden Hour | 10 | 3 Perfect | Score 15 | Big low sun, amber light on the roofs, golden dust |
| 4 | Between the Minarets | 12 | 4 Perfect | Score 19 | Violet afterglow, minarets and a domed mosque; jumps alternate short (≈4–4.9) and long (≈6.3–7.1) |
| 5 | Lanterns over Baščaršija | 10 | 3 Perfect in a row | Score 17 | Dusk over the bazaar, Sebilj, fireflies and a lantern on the last roof |

Level 20 **A Letter from Sarajevo** reuses the old finale route and evening
palette under the moon, ends at the letter and unlocks the postcard
**Greetings from Sarajevo**.

## Screens

- **Journey map** (`JourneyScreen`, full screen): an illustrated chapter
  map with all three city tabs enabled. The route winds up from level 1 to
  20, with medallions for cleared, current, locked and milestone stops, the
  player's cat at the current stop, and map art (river and bridge, houses,
  landmarks, hills, compass). A bottom sheet holds the selected level's
  story, objectives and Play, plus Classic and Bonus. `JourneyMap` lays out
  all 20 stops and scrolls. A locked city shows
  `journey.chapter_locked` naming the chapter to finish; a cleared chapter
  passes the baton to the next open city when the map opens.
- **In-game strip** (`JourneyHud`): the level name, one pip per rooftop and
  two goal chips with live progress. A chip turns amber with a soft chime
  when its target is reached.
- **Result card** (`JourneyResultScreen`): stars and objective rows fill in
  together, with a rising chime and an optional haptic per star. A fall
  stays in Journey, showing the rooftops crossed, the kept stars and
  Try again.
- **Travel journal** (`JournalScreen`, full screen): one notebook page per
  city, opened for the chapter currently shown on the map. It holds 20 inked
  passport stamps, a handwritten memory per cleared level, the star tally and
  the city's postcard taped in (a sealed envelope with a note naming the
  finale until earned). Handwriting uses Caveat (OFL).
- **Postcards** (`PostcardDef` in `resources/journey/postcards/`,
  `PostcardView`, `PostcardScreen`): one per city (`sarajevo_letter`,
  `istanbul_letter`, `paris_letter`). Each has a front and a back, with city
  lettering, its own stamp motif (Sebilj, dome or tower), postmark and
  handwritten letter, and turns over on tap. The caption names the city. A
  dedicated `illustration` texture is used when present; until then the front
  is composed from the city's painted skyline renders and the player's cat.

## Progression rules

- Chapters are travelled in order. Sarajevo is open from the start; Istanbul
  opens once all 20 Sarajevo levels are completed, and Paris once Istanbul is
  cleared (`JourneyBook.is_chapter_open`). Within an open chapter, level 1 is
  available and each next level opens when the previous one is **completed**.
  Stars never gate progress.
- Stars are earned once and kept. A worse run never removes a star or lowers the
  best score.
- Journey has no new currency, no energy and no timers. It grants no
  Journey-specific coins. Achievements still count its roofs, like every other
  mode.
- Journey has no ad breaks, test interstitials or revives. Real ads and
  purchases stay disabled.

## Save format

`ProgressionStore.state.journey` looks like this:

```
{"levels": {"sarajevo_01": {"stars": 0..7 bitmask, "best": int,
            "perfects": int, "clears": int, "plays": int}, ...},
 "postcards": ["sarajevo_letter", "istanbul_letter", "paris_letter"]}
```

The schema version stays at 2. Builds from before Journey ignore the key and
carry it forward when they write, so switching builds on a test phone keeps both
the collection and Journey progress. `JourneyBook.sanitize` drops a malformed
entry on its own and leaves the rest of the save untouched.

## Tests and tools

- `tools/gen_journey.py`: deterministic generator/validator for the 60
  levels, chapters, postcards and locale strings. `--check` is a fast
  geometry sanity pass.
- `tests/unit/test_journey.gd`: all 60 levels validated (routes, perfectability,
  no overlaps, façades, objectives, unique atmospheres, landmarks/motes,
  chapter gating, finale postcards) and save compatibility.
- `tests/ui_smoke.gd`: chapter screen, 20 stops, chapter tabs and locking,
  star card, milestone vs finale, next level, postcards and 20-stamp journal.
- `tests/autopilot.gd --mode=integration`: plays First Paws with real input,
  checks three stars, persistence and the Next level button.
- `tests/visual/journey_tour.tscn`: screenshots of the menu, all three
  chapters, representative levels, finales, postcards, journals and Bosnian
  strings.
- `tests/visual/journey_review.tscn`: the full creative-review gallery, played
  with real input.
- `tests/visual/journey_perf.tscn`: frame time, draw calls and primitives per
  level and page. Run the same file in another checkout to compare.

  ```
  godot --path . --resolution 720x1560 res://tests/visual/journey_tour.tscn -- --out=/abs/dir
  ```
