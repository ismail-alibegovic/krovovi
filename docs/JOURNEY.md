# Journey Mode

A cat travels the rooftops of Sarajevo, Istanbul and Paris. The long-term plan is
60 handcrafted levels, 20 per city. This milestone ships **Sarajevo levels 1–5**
as a vertical slice.

## How it fits the existing game

Journey reuses everything that makes a run. Only the route data is new.

| Piece | Reused as is | Journey-specific |
|---|---|---|
| Route geometry | `RouteDef`, `RouteStep`, `RooftopDef`, `RouteManager` | Each level holds its own `RouteDef` |
| Jumping, landing, camera, scoring | `Game`, `JumpTuning`, `LandingEvaluator`, `CameraRig`, `ScoreManager` | Nothing. The tuning is untouched. |
| Sarajevo look | `Rooftop.SarajevoFacade`, city ground, horizon, haze | Façade per step comes from level data |
| Saves | `ProgressionStore` (checksummed, two slots) | Optional `journey` section, see below |
| UI | `ModalOverlay`, `CardPanel`, `SoftButton`, `Typo`, `Pal`, `UiDraw` | Chapter screen, star card, journal, postcard |

`route_id` is `"journey"` and `Game.journey_level` is set by `Main`. Every
`Game` change is a branch on that id.

Classic and Bonus keep their ids, records and cloud sync. Their buttons moved
from the main menu to the chapter screen's **Classic routes** row. The main
menu's former Classic button opens Journey.

## Authoring a level

`resources/journey/<city>/level_NN.tres` is a `JourneyLevel`. It contains:

- `id`, `city`, `number` (1–20), `title_key` and `story_key`. Add both keys to
  `localization/en.json` and `localization/bs.json`.
- `route`: start roof plus jumps, written exactly like `resources/routes/*.tres`.
- `objectives`: three `JourneyObjective`s. Star 1 is always `COMPLETE`. The
  other kinds are `SCORE_AT_LEAST`, `PERFECTS_AT_LEAST` and
  `PERFECT_STREAK_AT_LEAST`. Each star needs a completed run.
- `facades`: one `Rooftop.SarajevoFacade` value per step. Use 0 for the plain
  style. Each façade must sit on the rooftop design it was painted for:
  - Mahala: `terracotta_wide` or `garden`
  - Bazaar: `flat_chimney`
  - Townhouse: `townhouse`
  - Avlija: `terracotta_small`
  - Doksat: `skylight_hall`
- `intro_relief`: reuse Classic's gentler rim on the first two jumps.
- `atmosphere`: a `JourneyAtmosphere` with the level's look. It sets the sky
  gradient, the sun or moon (height, size, colour), stars, clouds and birds,
  and a gentle `world_grade` tint over the rooftops, street and cat. It also
  sets the far-house haze and skyline tint, ambient motes (dust or
  fireflies), a horizon landmark (minarets or Sebilj) and the marker on the
  last roof (lantern or letter). It is presentation only: Game applies it as
  a world modulate and a decorative marker, and Main applies the sky and
  landmarks. Nothing reaches jump, landing, camera or score code.
- `milestone` / `reward_postcard`: the chapter finale and its postcard id.
  Postcard ids are listed in `JourneyCatalog.POSTCARDS`.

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

## The Sarajevo slice

| # | Level | Jumps | ★2 | ★3 | Atmosphere |
|---|---|---|---|---|---|
| 1 | First Paws | 6 | 2 Perfect | Score 9 | Warm late afternoon, high soft sun, birds |
| 2 | Above the Mahala | 8 | 3 Perfect | Score 12 | Blue hour, every house a traditional façade, fireflies |
| 3 | Golden Hour | 10 | 3 Perfect | Score 15 | Big low sun, amber light on the roofs, golden dust |
| 4 | Between the Minarets | 12 | 4 Perfect | Score 19 | Violet afterglow, two minarets and a domed mosque; jumps alternate short (≈4–4.9) and long (≈6.3–7.1) |
| 5 | A Letter from Sarajevo | 10 | 3 Perfect in a row | Score 17 | Evening under a crescent moon, Sebilj and lantern string, the letter waiting on the last roof |

Level 5 is the chapter milestone. Completing it the first time unlocks the
postcard **Greetings from Sarajevo**.

## Screens

- **Journey map** (`JourneyScreen`, full screen): an illustrated chapter
  map. The route winds up from level 1, with medallions for cleared,
  current, locked and milestone stops, the player's cat at the current stop,
  and map art (river and bridge, houses, landmarks, hills, compass). A
  bottom sheet holds the selected level's story, objectives and Play, plus
  Classic and Bonus. `JourneyMap` lays out any level count up to 20 and
  scrolls.
- **In-game strip** (`JourneyHud`): the level name, one pip per rooftop and
  two goal chips with live progress. A chip turns amber with a soft chime
  when its target is reached.
- **Result card** (`JourneyResultScreen`): stars and objective rows fill in
  together, with a rising chime and an optional haptic per star. A fall
  stays in Journey, showing the rooftops crossed, the kept stars and
  Try again.
- **Travel journal** (`JournalScreen`, full screen): a notebook page with
  inked passport stamps, handwritten memories per cleared level and the
  postcard taped in. Handwriting uses Caveat (OFL).
- **Postcards** (`PostcardDef` in `resources/journey/postcards/`,
  `PostcardView`, `PostcardScreen`): each postcard has a front and a back,
  with city lettering, stamp, postmark and a handwritten letter, and turns
  over on tap. A dedicated `illustration` texture is used when present.
  Until then the front is composed from the city's painted skyline renders
  and the player's painted cat.

## Progression rules

- Level 1 is always open. Each next level opens when the previous one is
  **completed**. Stars never gate progress.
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
            "perfects": int, "clears": int, "plays": int}},
 "postcards": ["sarajevo_letter"]}
```

The schema version stays at 2. Builds from before Journey ignore the key and
carry it forward when they write, so switching builds on a test phone keeps both
the collection and Journey progress. `JourneyBook.sanitize` drops a malformed
entry on its own and leaves the rest of the save untouched.

## Tests and tools

- `tests/unit/test_journey.gd`: content validation, progression and save
  compatibility.
- `tests/ui_smoke.gd`: chapter screen, locked levels, star card, next level,
  postcard and journal.
- `tests/autopilot.gd --mode=integration`: plays First Paws with real input,
  checks three stars, persistence and the Next level button.
- `tests/visual/journey_tour.tscn`: screenshots of every Journey screen.
- `tests/visual/journey_review.tscn`: the full creative-review gallery, played
  with real input.
- `tests/visual/journey_perf.tscn`: frame time, draw calls and primitives per
  level and page. Run the same file in another checkout to compare.

  ```
  godot --path . --resolution 720x1560 res://tests/visual/journey_tour.tscn -- --out=/abs/dir
  ```
