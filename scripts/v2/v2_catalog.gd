class_name V2Catalog
extends RefCounted
## Hand-authored 5-level Sarajevo 2.0 experimental chapter.
## Completely isolated from the 60 legacy Journey levels (JourneyCatalog).
## Every level teaches or spotlights a distinct player decision, atmosphere,
## mechanic, objective set, and keepsake reward.

const CHAPTER_ID := "sarajevo_v2"
const LEVEL_IDS := [
	"v2_sarajevo_01",
	"v2_sarajevo_02",
	"v2_sarajevo_03",
	"v2_sarajevo_04",
	"v2_sarajevo_05",
]

## Keepsakes earned across the 5 Sarajevo 2.0 levels.
const KEEPSAKES := {
	"warm_tile": {"level": "v2_sarajevo_01", "icon": "tile", "color": Color("d9865b")},
	"copper_charm": {"level": "v2_sarajevo_02", "icon": "charm", "color": Color("f3be6d")},
	"golden_feather": {"level": "v2_sarajevo_03", "icon": "feather", "color": Color("ffd97d")},
	"minaret_compass": {"level": "v2_sarajevo_04", "icon": "compass", "color": Color("a6b8f2")},
	"sebilj_lantern": {"level": "v2_sarajevo_05", "icon": "lantern", "color": Color("ffb85c")},
}

static var _levels: Array[V2Level] = []


static func all_levels() -> Array[V2Level]:
	if _levels.is_empty():
		_levels = [
			_build_level_01(),
			_build_level_02(),
			_build_level_03(),
			_build_level_04(),
			_build_level_05(),
		]
	return _levels


static func level(level_id: String) -> V2Level:
	for lv in all_levels():
		if lv.id == level_id:
			return lv
	return null


static func level_at(number: int) -> V2Level:
	var list := all_levels()
	if number < 1 or number > list.size():
		return null
	return list[number - 1]


static func next_level(level_id: String) -> V2Level:
	var idx := LEVEL_IDS.find(level_id)
	if idx < 0 or idx + 1 >= LEVEL_IDS.size():
		return null
	return level(LEVEL_IDS[idx + 1])


static func _make_atm(
	mood: String,
	sky_top: Color,
	sky_mid: Color,
	sky_horizon: Color,
	celestial: JourneyAtmosphere.Celestial,
	celestial_h: float,
	celestial_x: float,
	celestial_col: Color,
	stars: float,
	clouds: float,
	cloud_tint: Color,
	birds: int,
	world_grade: Color,
	haze: Color,
	skyline_grade: Color,
	motes: JourneyAtmosphere.Motes,
	mote_count: int,
	landmark: JourneyAtmosphere.Landmark,
	dest: JourneyAtmosphere.Destination
) -> JourneyAtmosphere:
	var a := JourneyAtmosphere.new()
	a.mood = mood
	a.sky_top = sky_top
	a.sky_mid = sky_mid
	a.sky_horizon = sky_horizon
	a.celestial = celestial
	a.celestial_height = celestial_h
	a.celestial_x = celestial_x
	a.celestial_scale = 1.0
	a.celestial_color = celestial_col
	a.stars = stars
	a.clouds = clouds
	a.cloud_tint = cloud_tint
	a.birds = birds
	a.world_grade = world_grade
	a.haze = haze
	a.skyline_grade = skyline_grade
	a.motes = motes
	a.mote_count = mote_count
	a.landmark = landmark
	a.destination = dest
	return a


# ---------------------------------------------------------------------------
# Level 1 — Prvi prelaz / First Crossing
# 5 welcoming jumps with deliberately varied short & long gaps plus one gentle
# step-up. Fading onboarding charge guide on jumps 1..3 only; pure feel after.
# ---------------------------------------------------------------------------
static func _build_level_01() -> V2Level:
	var lv := V2Level.new()
	lv.id = "v2_sarajevo_01"
	lv.number = 1
	lv.title_key = "v2.sarajevo.01.title"
	lv.story_key = "v2.sarajevo.01.story"
	lv.mechanic_key = "v2.mech.onboarding"
	lv.memory_key = "v2.sarajevo.01.memory"
	lv.keepsake_id = "warm_tile"
	lv.intro_onboarding = true
	lv.atmosphere = _make_atm(
		"v2_welcome",
		Color("263156"), Color("6c5f86"), Color("f0b47c"),
		JourneyAtmosphere.Celestial.SUN, 0.13, 0.72, Color("ffd494"),
		0.15, 0.9, Color(0.95, 0.78, 0.62, 0.34), 4,
		Color(1.04, 1.0, 0.95, 1.0), Color(0.54, 0.45, 0.49, 1.0), Color(1.08, 1.01, 0.98, 1.0),
		JourneyAtmosphere.Motes.DUST, 14,
		JourneyAtmosphere.Landmark.NONE, JourneyAtmosphere.Destination.LANTERN
	)
	lv.steps = [
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.0, 0.0, Rooftop.SarajevoFacade.MAHALA),
		# Short welcoming leap
		V2Step.make("terracotta_small", Vector2i(1, 0), 0.90, 0.0, Rooftop.SarajevoFacade.AVLIJA),
		# Medium stretch across a garden courtyard
		V2Step.make("garden", Vector2i(1, 0), 1.25, 0.0, Rooftop.SarajevoFacade.DOKSAT),
		# Longer rhythmic leap onto chimney roof (onboarding fades to 0.25 -> 0)
		V2Step.make("flat_chimney", Vector2i(0, 1), 1.75, 0.15, Rooftop.SarajevoFacade.MAHALA),
		# Gentle step-up onto skylight terrace
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.10, 0.55, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Safe landing finale
		V2Step.make("garden", Vector2i(0, 1), 1.25, 0.25, Rooftop.SarajevoFacade.BAZAAR),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.PERFECTS_AT_LEAST, 2),
		V2Objective.new(V2Objective.Kind.SCORE_AT_LEAST, 10),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 2 — Skriveni privjesak / The Hidden Charm
# Two routes converge cleanly: the wide Safe route vs the narrow elevated
# route holding the Hidden Charm, plus a second off-center charm near the end.
# ---------------------------------------------------------------------------
static func _build_level_02() -> V2Level:
	var lv := V2Level.new()
	lv.id = "v2_sarajevo_02"
	lv.number = 2
	lv.title_key = "v2.sarajevo.02.title"
	lv.story_key = "v2.sarajevo.02.story"
	lv.mechanic_key = "v2.mech.collectibles"
	lv.memory_key = "v2.sarajevo.02.memory"
	lv.keepsake_id = "copper_charm"
	lv.atmosphere = _make_atm(
		"v2_mahala",
		Color("2a3a5e"), Color("78647f"), Color("e8a674"),
		JourneyAtmosphere.Celestial.SUN, 0.16, 0.65, Color("ffca82"),
		0.05, 1.0, Color(0.95, 0.77, 0.62, 0.30), 5,
		Color(1.03, 0.99, 0.93, 1.0), Color(0.56, 0.46, 0.48, 1.0), Color(1.06, 1.0, 0.96, 1.0),
		JourneyAtmosphere.Motes.DUST, 18,
		JourneyAtmosphere.Landmark.NONE, JourneyAtmosphere.Destination.LANTERN
	)
	lv.steps = [
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.0, 0.0, Rooftop.SarajevoFacade.MAHALA),
		# Step 1: Launchpad overlooking the converging fork
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.10, 0.0, Rooftop.SarajevoFacade.AVLIJA),
		# Step 2: FORK — Safe wide route (East) vs Narrow elevated route (South) with the Hidden Charm!
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.10, 0.0, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("terracotta_small", 1.75, 0.40, Rooftop.SarajevoFacade.DOKSAT, "v2.branch.safe_btn", "v2.branch.charm_btn")
			.with_collectible(Vector2.ZERO, true),
		# Step 3: Convergence courtyard
		V2Step.make("garden", Vector2i(0, 1), 1.20, 0.15, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Step 4: Mid-height chimney roof
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.35, 0.35, Rooftop.SarajevoFacade.BAZAAR),
		# Step 5: Second optional Copper Charm tucked off-center for bold hold timing
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.25, 0.25, Rooftop.SarajevoFacade.MAHALA)
			.with_collectible(Vector2(1.00, 0.0), false),
		# Step 6: Safe destination
		V2Step.make("garden", Vector2i(0, 1), 1.25, 0.0, Rooftop.SarajevoFacade.DOKSAT),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 1),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 2),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 3 — Iznad mahale / Above the Mahala
# Uneven Sarajevo hillside heights (-0.25 courtyard up to +1.00 tower ridge).
# Players identify the elevated sequence (Low Courtyard vs High Terrace) and
# carry rhythmic Perfect timing across stepped heights into Roof Flow.
# ---------------------------------------------------------------------------
static func _build_level_03() -> V2Level:
	var lv := V2Level.new()
	lv.id = "v2_sarajevo_03"
	lv.number = 3
	lv.title_key = "v2.sarajevo.03.title"
	lv.story_key = "v2.sarajevo.03.story"
	lv.mechanic_key = "v2.mech.flow"
	lv.memory_key = "v2.sarajevo.03.memory"
	lv.keepsake_id = "golden_feather"
	lv.atmosphere = _make_atm(
		"v2_golden",
		Color("2c2b4e"), Color("8d5866"), Color("f6b162"),
		JourneyAtmosphere.Celestial.SUN, 0.09, 0.54, Color("ffd47a"),
		0.10, 0.85, Color(1.0, 0.78, 0.50, 0.38), 6,
		Color(1.08, 0.99, 0.88, 1.0), Color(0.64, 0.45, 0.42, 1.0), Color(1.12, 0.98, 0.88, 1.0),
		JourneyAtmosphere.Motes.DUST, 26,
		JourneyAtmosphere.Landmark.NONE, JourneyAtmosphere.Destination.LANTERN
	)
	lv.steps = [
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.0, 0.0, Rooftop.SarajevoFacade.MAHALA),
		# Step 1: Step down into lower mahala roof
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.05, -0.20, Rooftop.SarajevoFacade.AVLIJA),
		# Step 2: Climb to mid balcony launchpad
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.30, 0.35, Rooftop.SarajevoFacade.DOKSAT),
		# Step 3: ELEVATION SEQUENCE FORK — Low Courtyard (-0.20) vs High Tower Terrace (+0.95) with Golden Charm!
		V2Step.make("garden", Vector2i(1, 0), 1.15, -0.20, Rooftop.SarajevoFacade.AVLIJA)
			.with_branch("old_tower", 1.75, 0.95, Rooftop.SarajevoFacade.DOKSAT, "v2.branch.low_btn", "v2.branch.high_btn")
			.with_collectible(Vector2.ZERO, true),
		# Step 4: Elevated ridge convergence
		V2Step.make("skylight_hall", Vector2i(0, 1), 1.35, 0.50, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Step 5: High minaret-view step
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.55, 0.85, Rooftop.SarajevoFacade.BAZAAR),
		# Step 6: Swooping drop onto broad terrace
		V2Step.make("townhouse", Vector2i(1, 0), 1.75, 0.25, Rooftop.SarajevoFacade.MAHALA),
		# Step 7: Sunset finish roof
		V2Step.make("terracotta_wide", Vector2i(0, 1), 1.30, 0.10, Rooftop.SarajevoFacade.DOKSAT),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.FLOW_STREAK_AT_LEAST, 3),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 1),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 4 — Nedostajući dijelovi / The Missing Pieces
# Collect 3 scattered charms across branching rooftops before the finish.
# Jumping blindly toward the default highlighted roofs skips Pieces #1 & #3,
# while Piece #2 sits tucked off-center — rewarding observation & planning.
# Every path reaches the destination cleanly (zero soft-locks).
# ---------------------------------------------------------------------------
static func _build_level_04() -> V2Level:
	var lv := V2Level.new()
	lv.id = "v2_sarajevo_04"
	lv.number = 4
	lv.title_key = "v2.sarajevo.04.title"
	lv.story_key = "v2.sarajevo.04.story"
	lv.mechanic_key = "v2.mech.branching"
	lv.memory_key = "v2.sarajevo.04.memory"
	lv.keepsake_id = "minaret_compass"
	lv.atmosphere = _make_atm(
		"v2_minarets",
		Color("1a2244"), Color("4d4776"), Color("c98472"),
		JourneyAtmosphere.Celestial.MOON, 0.22, 0.28, Color("f6e3bf"),
		0.55, 0.75, Color(0.68, 0.62, 0.78, 0.28), 3,
		Color(0.96, 0.96, 1.04, 1.0), Color(0.36, 0.34, 0.49, 1.0), Color(0.94, 0.92, 1.06, 1.0),
		JourneyAtmosphere.Motes.FIREFLIES, 16,
		JourneyAtmosphere.Landmark.NONE, JourneyAtmosphere.Destination.LANTERN
	)
	lv.steps = [
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.0, 0.0, Rooftop.SarajevoFacade.MAHALA),
		# Step 1: Launchpad before Fork 1
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.AVLIJA),
		# Step 2: FORK 1 — Direct Roof (no charm) vs Side Tower ★ (Missing Piece #1)
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("old_tower", 1.90, 0.55, Rooftop.SarajevoFacade.DOKSAT, "v2.branch.direct_btn", "v2.branch.charm_btn")
			.with_collectible(Vector2.ZERO, true),
		# Step 3: Convergence courtyard
		V2Step.make("garden", Vector2i(0, 1), 1.20, 0.10, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Step 4: Precision roof holding Missing Piece #2 tucked near the leading edge (deliberate shorter hold!)
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.35, 0.25, Rooftop.SarajevoFacade.BAZAAR)
			.with_collectible(Vector2(-0.75, 0.0), false),
		# Step 5: FORK 2 — Lower Lane (no charm) vs High Overlook ★ (Missing Piece #3)
		V2Step.make("terracotta_small", Vector2i(0, 1), 1.35, 0.15, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("old_tower", 1.95, 0.65, Rooftop.SarajevoFacade.DOKSAT, "v2.branch.direct_btn", "v2.branch.charm_btn")
			.with_collectible(Vector2.ZERO, true),
		# Step 6: Convergence courtyard
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.25, 0.20, Rooftop.SarajevoFacade.AVLIJA),
		# Step 7: Destination roof
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.25, 0.0, Rooftop.SarajevoFacade.BAZAAR),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 2),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 3),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 5 — Svjetlo Baščaršije / Light of Baščaršija
# Route-dependent nighttime bazaar lantern puzzle ending at the Sebilj finale!
# TWO lantern forks mean your chosen route directly determines whether you
# illuminate 3 (direct), 4 (one detour), or all 5 lanterns (full mastery).
# ---------------------------------------------------------------------------
static func _build_level_05() -> V2Level:
	var lv := V2Level.new()
	lv.id = "v2_sarajevo_05"
	lv.number = 5
	lv.title_key = "v2.sarajevo.05.title"
	lv.story_key = "v2.sarajevo.05.story"
	lv.mechanic_key = "v2.mech.lanterns"
	lv.memory_key = "v2.sarajevo.05.memory"
	lv.keepsake_id = "sebilj_lantern"
	lv.milestone = true
	lv.is_night_bazaar = true
	lv.sebilj_finale = true
	lv.atmosphere = _make_atm(
		"v2_bazaar_night",
		Color("0d1328"), Color("1f2848"), Color("564263"),
		JourneyAtmosphere.Celestial.MOON, 0.26, 0.74, Color("ffe2a8"),
		0.92, 0.45, Color(0.32, 0.34, 0.52, 0.24), 0,
		Color(0.90, 0.91, 1.02, 1.0), Color(0.20, 0.20, 0.34, 1.0), Color(0.84, 0.85, 1.0, 1.0),
		JourneyAtmosphere.Motes.FIREFLIES, 28,
		JourneyAtmosphere.Landmark.NONE, JourneyAtmosphere.Destination.LETTER
	)
	lv.steps = [
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.0, 0.0, Rooftop.SarajevoFacade.BAZAAR),
		# Step 1: Shared Bazaar Lantern #1 (amber)
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.MAHALA)
			.with_lantern(false, Color("ffb85c")),
		# Step 2: Launchpad before Lantern Fork 1
		V2Step.make("terracotta_small", Vector2i(0, 1), 1.25, 0.15, Rooftop.SarajevoFacade.AVLIJA),
		# Step 3: FORK 1 — Direct Lane (no lantern) vs Lantern Balcony ✦ (Lantern #2 + bonus charm!)
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.TOWNHOUSE)
			.with_branch("old_tower", 1.85, 0.55, Rooftop.SarajevoFacade.DOKSAT, "v2.branch.direct_btn", "v2.branch.lantern_btn")
			.with_lantern(true, Color("ffd97d"))
			.with_collectible(Vector2.ZERO, true),
		# Step 4: Convergence + Shared Lantern #3
		V2Step.make("garden", Vector2i(0, 1), 1.20, 0.15, Rooftop.SarajevoFacade.BAZAAR)
			.with_lantern(false, Color("ff8c5a")),
		# Step 5: Launchpad before Lantern Fork 2
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.30, 0.25, Rooftop.SarajevoFacade.DOKSAT),
		# Step 6: FORK 2 — Quiet Alley (no lantern) vs Coppersmith Roof ✦ (Lantern #4!)
		V2Step.make("skylight_hall", Vector2i(0, 1), 1.25, 0.10, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("terracotta_small", 1.90, 0.55, Rooftop.SarajevoFacade.BAZAAR, "v2.branch.direct_btn", "v2.branch.lantern_btn")
			.with_lantern(true, Color("ffaa52")),
		# Step 7: Convergence + Final pre-square Lantern #5
		V2Step.make("garden", Vector2i(1, 0), 1.25, 0.20, Rooftop.SarajevoFacade.MAHALA)
			.with_lantern(false, Color("ffe082")),
		# Step 8: Baščaršija Sebilj Finale Roof!
		V2Step.make("terracotta_wide", Vector2i(0, 1), 1.35, 0.0, Rooftop.SarajevoFacade.BAZAAR),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.LANTERNS_LIT, 4),
		V2Objective.new(V2Objective.Kind.LANTERNS_LIT, 5),
	]
	return lv
