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
# Level 1 — Prve šape / First Paws
# 5 welcoming jumps. First-jump micro-onboarding + auto-fading distance guide,
# wide traditional roofs, and one gentle elevation step on Jump 4 after basics
# are established.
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
		V2Step.make("terracotta_wide", Vector2i(1, 0), 0.85, 0.0, Rooftop.SarajevoFacade.AVLIJA),
		V2Step.make("garden", Vector2i(1, 0), 0.80, 0.0, Rooftop.SarajevoFacade.DOKSAT),
		V2Step.make("flat_chimney", Vector2i(0, 1), 1.05, 0.0, Rooftop.SarajevoFacade.MAHALA),
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.10, 0.55, Rooftop.SarajevoFacade.TOWNHOUSE),
		V2Step.make("garden", Vector2i(0, 1), 1.15, 0.30, Rooftop.SarajevoFacade.BAZAAR),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.PERFECTS_AT_LEAST, 2),
		V2Objective.new(V2Objective.Kind.SCORE_AT_LEAST, 9),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 2 — Iznad mahale / Above the Mahala
# 6 jumps across narrow & wide mahala houses. Introduces 3 intentionally placed
# optional Copper Charms (off-center precision holds so they are earned rather
# than auto-awarded).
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
		# Charm 1: slightly forward of center on a wide terracotta roof (hold a beat longer).
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.DOKSAT)
			.with_collectible(Vector2(1.15, 0.0)),
		V2Step.make("terracotta_small", Vector2i(0, 1), 1.30, 0.35, Rooftop.SarajevoFacade.AVLIJA),
		# Charm 2: near the leading half of a townhouse (controlled shorter release).
		V2Step.make("townhouse", Vector2i(0, 1), 1.45, 0.20, Rooftop.SarajevoFacade.TOWNHOUSE)
			.with_collectible(Vector2(0.0, -1.05)),
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.40, 0.55, Rooftop.SarajevoFacade.BAZAAR),
		# Charm 3: deep pocket on a wide skylight roof (bold precision leap).
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.30, 0.35, Rooftop.SarajevoFacade.MAHALA)
			.with_collectible(Vector2(1.05, 0.0)),
		V2Step.make("garden", Vector2i(0, 1), 1.35, 0.0, Rooftop.SarajevoFacade.DOKSAT),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 2),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 3),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 3 — Zlatni sat / Golden Hour
# 7 rhythmic alternating short/medium/long hops that teach and celebrate
# Roof Flow (3 consecutive Perfects ignite golden Flow aura + Flow Surge).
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
		# Short -> Medium -> Long -> Short -> Medium -> Long -> Finish cadence!
		V2Step.make("terracotta_small", Vector2i(1, 0), 0.95, 0.0, Rooftop.SarajevoFacade.AVLIJA),
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.65, 0.30, Rooftop.SarajevoFacade.DOKSAT),
		V2Step.make("garden", Vector2i(0, 1), 2.10, 0.15, Rooftop.SarajevoFacade.MAHALA),
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.00, 0.45, Rooftop.SarajevoFacade.BAZAAR),
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.75, 0.25, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Bonus golden charm placed right at the Flow apex (step 6).
		V2Step.make("old_tower", Vector2i(0, 1), 1.95, 0.65, Rooftop.SarajevoFacade.DOKSAT)
			.with_collectible(Vector2.ZERO, false, true),
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.35, 0.15, Rooftop.SarajevoFacade.MAHALA),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.FLOW_STREAK_AT_LEAST, 3),
		V2Objective.new(V2Objective.Kind.SCORE_AT_LEAST, 18),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 4 — Između munara / Between the Minarets
# 7 jumps featuring TWO clear, fair diamond route choices (Step 2 and Step 5):
#   Safe default roof (wide, lower) vs Risk/Shortcut roof (smaller, elevated,
#   carrying a shimmering Copper Charm). Both converge cleanly with pure
#   cardinal jumps!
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
		# Step 2: FORK 1 — Safe wide terracotta along (1,0) vs Risk elevated tower along (0,1) with Charm!
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("old_tower", 1.95, 0.55, Rooftop.SarajevoFacade.DOKSAT)
			.with_collectible(Vector2.ZERO, true),
		# Step 3: Convergence roof 1
		V2Step.make("garden", Vector2i(0, 1), 1.20, 0.10, Rooftop.SarajevoFacade.TOWNHOUSE),
		# Step 4: Launchpad before Fork 2
		V2Step.make("flat_chimney", Vector2i(1, 0), 1.30, 0.25, Rooftop.SarajevoFacade.BAZAAR),
		# Step 5: FORK 2 — Safe wide skylight along (0,1) vs Risk elevated small roof along (1,0) with Charm!
		V2Step.make("skylight_hall", Vector2i(0, 1), 1.25, 0.15, Rooftop.SarajevoFacade.MAHALA)
			.with_branch("terracotta_small", 2.00, 0.65, Rooftop.SarajevoFacade.DOKSAT)
			.with_collectible(Vector2.ZERO, true),
		# Step 6: Convergence roof 2
		V2Step.make("garden", Vector2i(1, 0), 1.25, 0.20, Rooftop.SarajevoFacade.AVLIJA),
		# Step 7: Destination roof
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.35, 0.0, Rooftop.SarajevoFacade.BAZAAR),
	]
	lv.objectives = [
		V2Objective.new(V2Objective.Kind.COMPLETE, 0),
		V2Objective.new(V2Objective.Kind.BRANCH_TAKEN, 1),
		V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 2),
	]
	return lv


# ---------------------------------------------------------------------------
# Level 5 — Fenjeri nad Baščaršijom / Lanterns over Baščaršija
# 8-jump nighttime bazaar milestone! Landing on designated roofs ignites
# hanging copper bazaar lanterns with warm light pools and harmonic chime
# escalation. Includes 1 optional lantern branch and ends at a Sebilj-inspired
# copper pavilion with an exclusive keepsake milestone reward.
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
		# Lantern 1: Copper amber
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.MAHALA)
			.with_lantern(false, Color("ffb85c")),
		# Lantern 2: Warm ruby-amber
		V2Step.make("flat_chimney", Vector2i(0, 1), 1.35, 0.25, Rooftop.SarajevoFacade.BAZAAR)
			.with_lantern(false, Color("ff8c5a")),
		# Step 3: Launchpad before Bazaar Alley Fork
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.25, 0.15, Rooftop.SarajevoFacade.AVLIJA),
		# Step 4: Bazaar Fork — Safe roof (no lantern) vs Risk balcony roof with Lantern 3 + Charm!
		V2Step.make("terracotta_wide", Vector2i(1, 0), 1.15, 0.0, Rooftop.SarajevoFacade.TOWNHOUSE)
			.with_branch("old_tower", 1.90, 0.55, Rooftop.SarajevoFacade.DOKSAT)
			.with_lantern(true, Color("ffd97d"))
			.with_collectible(Vector2.ZERO, true),
		# Step 5: Convergence + Lantern 4
		V2Step.make("garden", Vector2i(0, 1), 1.20, 0.10, Rooftop.SarajevoFacade.BAZAAR)
			.with_lantern(false, Color("ffaa52")),
		# Step 6: Narrow rhythmic approach
		V2Step.make("terracotta_small", Vector2i(1, 0), 1.45, 0.35, Rooftop.SarajevoFacade.DOKSAT),
		# Step 7: Final pre-square lantern (Lantern 5)
		V2Step.make("skylight_hall", Vector2i(1, 0), 1.50, 0.20, Rooftop.SarajevoFacade.MAHALA)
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
