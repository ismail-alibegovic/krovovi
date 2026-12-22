extends TestCase
## Journey Mode: all 60 handcrafted levels (Sarajevo, Istanbul, Paris) are
## physically achievable with the shipped tuning, their stars are attainable,
## the cities open in travel order, and progression persists safely in the
## shared ledger without disturbing existing saves.

const TEST_PATH := "user://unit_journey_ledger"
const FACADE_ROOFS := {
	# Rooftop.SarajevoFacade -> rooftop designs the façade was painted for
	# (the same pairings the Classic route and Endless already use).
	1: [&"terracotta_wide", &"garden"],
	2: [&"flat_chimney"],
	3: [&"townhouse"],
	4: [&"terracotta_small"],
	5: [&"skylight_hall"],
}
## Brief: Sarajevo level number -> jumps (the authored 1-5, plus the finale).
const BRIEF_JUMPS := {1: 6, 2: 8, 3: 10, 4: 12, 5: 10, 20: 10}

var tuning: JumpTuning


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(TEST_PATH + slot)


func teardown() -> void:
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(TEST_PATH + slot)


func _ledger() -> ProgressionStore:
	var s := ProgressionStore.new()
	s.path = TEST_PATH
	s.read()
	return s


func _sarajevo() -> JourneyChapter:
	return JourneyCatalog.chapter("sarajevo")


# ---------------------------------------------------------------------------
# Content
# ---------------------------------------------------------------------------
func test_three_chapters_ship_twenty_levels_each() -> void:
	var ids := {}
	var all: Array[JourneyLevel] = JourneyCatalog.all_levels()
	check_eq(all.size(), 60, "Journey ships 60 levels")
	for city: String in JourneyCatalog.CITY_ORDER:
		var ch := JourneyCatalog.chapter(city)
		if not check(ch != null, "%s chapter loads" % city):
			continue
		check_eq(ch.level_count(), 20, "%s has 20 levels" % city)
		check(ch.level_count() <= JourneyChapter.SLOTS, "a chapter holds at most 20 levels")
		check_eq(ch.city, city, "%s chapter city" % city)
		for i in ch.levels.size():
			var level := ch.levels[i]
			check_eq(level.number, i + 1, "%s level order" % city)
			check_eq(level.city, city, "%s level city" % city)
			check_eq(String(level.id), "%s_%02d" % [city, i + 1], "%s level id" % city)
			check(not ids.has(level.id), "unique id %s" % level.id)
			ids[level.id] = true
			if city == "sarajevo" and BRIEF_JUMPS.has(level.number):
				check_eq(level.jump_count(), BRIEF_JUMPS[level.number], "jumps of sarajevo_%02d" % level.number)
			check(Loc.t(level.title_key) != level.title_key, "%s has an English title" % level.id)
			check(Loc.t(level.story_key) != level.story_key, "%s has an English story" % level.id)
			check_eq(level.intro_relief, level.number == 1, "%s uses intro relief only on level 1" % level.id)
			check_eq(level.milestone, level.number in [5, 10, 15, 20], "%s milestone schedule" % level.id)
			if level.number == 20:
				check_eq(level.reward_postcard, city + "_letter", "%s finale rewards its letter" % level.id)
				check(JourneyCatalog.POSTCARDS.has(level.reward_postcard), "%s postcard is catalogued" % level.id)
				check_eq(JourneyCatalog.chapter_finale(level), level, "%s is its chapter's finale" % level.id)
			else:
				check_eq(level.reward_postcard, "", "%s does not reward a postcard" % level.id)
		check_eq(JourneyCatalog.chapter_finale(ch.level_at(1)), ch.level_at(20), "%s finale lookup" % city)
		check_eq(JourneyCatalog.next_level("%s_19" % city), ch.level_at(20), "%s next level reaches finale" % city)
		check(JourneyCatalog.next_level("%s_20" % city) == null, "no level after %s finale" % city)
	check_eq(JourneyCatalog.level("sarajevo_03"), _sarajevo().level_at(3), "catalog lookup by id")
	check_eq(JourneyCatalog.previous_city("sarajevo"), "", "Sarajevo is the first chapter")
	check_eq(JourneyCatalog.previous_city("istanbul"), "sarajevo", "Istanbul follows Sarajevo")
	check_eq(JourneyCatalog.previous_city("paris"), "istanbul", "Paris follows Istanbul")
	check_eq(JourneyCatalog.next_city("sarajevo"), "istanbul", "after Sarajevo comes Istanbul")
	check_eq(JourneyCatalog.next_city("istanbul"), "paris", "after Istanbul comes Paris")
	check_eq(JourneyCatalog.next_city("paris"), "", "Paris is the last chapter")


func test_every_level_passes_route_validation() -> void:
	for level in JourneyCatalog.all_levels():
		var rm := RouteManager.new(level.route)
		var warnings := rm.validate(tuning)
		check(warnings.is_empty(), "%s validates: %s" % [level.id, ", ".join(warnings)])


func test_every_jump_is_perfectable_from_any_safe_landing() -> void:
	# Simulate the real launch: the cat aims at the next landing centre from
	# wherever it stands, holds for the needed time, and the landing is judged
	# by the shipped LandingEvaluator. Standing points: the landing centre and
	# the four corners of the safe (non-teeter) landing area.
	for level in JourneyCatalog.all_levels():
		var rm := RouteManager.new(level.route)
		for i in rm.jump_count():
			var a := rm.roofs[i]
			var b := rm.roofs[i + 1]
			var relief := Game.EARLY_EDGE_RELIEF if level.intro_relief and i < 2 else 0.0
			var safe := a.landing_rect.grow(-tuning.edge_safe)
			var starts := [a.landing_center, safe.position, safe.end, Vector2(safe.position.x, safe.end.y), Vector2(safe.end.x, safe.position.y)]
			for from: Vector2 in starts:
				var required := from.distance_to(b.landing_center)
				var hold := tuning.charge_time_for_distance(required)
				var ok := check(hold <= tuning.max_charge_time and required >= tuning.min_distance, "%s jump %d reachable from %s" % [level.id, i + 1, from])
				if not ok:
					continue
				var dir := (b.landing_center - from).normalized()
				var landing := JumpCalculator.landing_point(from, dir, tuning.distance_for_charge(hold))
				var result := LandingEvaluator.evaluate(landing, b, tuning, dir, relief)
				check(result.is_perfect(), "%s jump %d perfect from %s" % [level.id, i + 1, from])
			var centre_hold := tuning.charge_time_for_distance(rm.center_distance(i))
			check(centre_hold >= 0.2, "%s jump %d is a real charge, not a tap (%.2fs)" % [level.id, i + 1, centre_hold])


func test_rooftops_never_overlap_anywhere_on_a_route() -> void:
	for level in JourneyCatalog.all_levels():
		var rm := RouteManager.new(level.route)
		for i in rm.roofs.size():
			for j in range(i + 1, rm.roofs.size()):
				var ri := Rect2(rm.roofs[i].center + rm.roofs[i].def.top_rect_local().position, rm.roofs[i].def.top_rect_local().size)
				var rj := Rect2(rm.roofs[j].center + rm.roofs[j].def.top_rect_local().position, rm.roofs[j].def.top_rect_local().size)
				check(not ri.intersects(rj), "%s roofs %d and %d overlap" % [level.id, i, j])


func test_levels_vary_as_the_brief_describes() -> void:
	var ch := _sarajevo()
	var mahala := RouteManager.new(ch.level_at(2).route)
	var widths := {}
	for roof in mahala.roofs:
		widths[snappedf(roof.def.width, 0.1)] = true
	check(widths.size() >= 4, "Above the Mahala uses rooftops of varied widths (%d)" % widths.size())
	var minarets := RouteManager.new(ch.level_at(4).route)
	var lo := INF
	var hi := 0.0
	for i in minarets.jump_count():
		lo = minf(lo, minarets.center_distance(i))
		hi = maxf(hi, minarets.center_distance(i))
	check(hi - lo >= 2.5, "Between the Minarets varies its distances (%.2f..%.2f)" % [lo, hi])
	var golden := ch.level_at(3)
	check(golden.objectives[1].kind == JourneyObjective.Kind.PERFECTS_AT_LEAST and golden.objectives[1].target == 3, "Golden Hour's optional goal is 3 Perfect landings")


func test_facades_match_their_painted_rooftops() -> void:
	for level in JourneyCatalog.all_levels():
		check_eq(level.facades.size(), level.route.steps.size(), "%s façade per step" % level.id)
		for i in level.route.steps.size():
			var facade := level.facade_for(i)
			if facade == 0:
				continue
			check(FACADE_ROOFS.has(facade) and FACADE_ROOFS[facade].has(level.route.steps[i].rooftop.id),
				"%s step %d façade %d fits %s" % [level.id, i, facade, level.route.steps[i].rooftop.id])
			check_eq(level.city, "sarajevo", "%s: only Sarajevo wears Sarajevo façades" % level.id)


func test_star_objectives_are_attainable_and_meaningful() -> void:
	for level in JourneyCatalog.all_levels():
		if not check_eq(level.objectives.size(), 3, "%s has three stars" % level.id):
			continue
		check_eq(level.objectives[0].kind, JourneyObjective.Kind.COMPLETE, "%s star 1 = complete" % level.id)
		var jumps := level.jump_count()
		for objective in level.objectives:
			match objective.kind:
				JourneyObjective.Kind.SCORE_AT_LEAST:
					check(objective.target > jumps and objective.target <= level.max_score(), "%s score target %d in (%d, %d]" % [level.id, objective.target, jumps, level.max_score()])
				JourneyObjective.Kind.PERFECTS_AT_LEAST, JourneyObjective.Kind.PERFECT_STREAK_AT_LEAST:
					check(objective.target >= 1 and objective.target <= jumps, "%s perfect target %d within %d jumps" % [level.id, objective.target, jumps])
		# A flawless run earns all three, a plain completion only the first.
		var flawless := {"completed": true, "score": level.max_score(), "perfects": jumps, "streak": jumps}
		check_eq(level.evaluate(flawless), [true, true, true] as Array[bool], "%s flawless run" % level.id)
		var plain := {"completed": true, "score": jumps, "perfects": 0, "streak": 0}
		check_eq(level.evaluate(plain), [true, false, false] as Array[bool], "%s plain completion" % level.id)
		var fall := {"completed": false, "score": level.max_score(), "perfects": jumps, "streak": jumps}
		check_eq(level.evaluate(fall), [false, false, false] as Array[bool], "%s fall earns nothing" % level.id)


# ---------------------------------------------------------------------------
# Progression
# ---------------------------------------------------------------------------
func test_levels_unlock_in_order_and_stars_are_kept() -> void:
	var ch := _sarajevo()
	var s := _ledger()
	var j: Dictionary = s.state.journey
	check(JourneyBook.is_unlocked(j, ch.level_at(1)), "level 1 open on a fresh save")
	check(not JourneyBook.is_unlocked(j, ch.level_at(2)), "level 2 locked on a fresh save")
	check_eq(JourneyBook.current_level(j, ch), ch.level_at(1), "you are at level 1")

	var next := s.state.duplicate(true)
	var fell := JourneyBook.record(next, ch.level_at(1), {"completed": false, "score": 4, "perfects": 2, "streak": 2})
	check(s.commit(next), "commit fall")
	check_eq(fell.stars, 0, "a fall earns no star")
	check(not JourneyBook.is_unlocked(s.state.journey, ch.level_at(2)), "a fall does not unlock")

	next = s.state.duplicate(true)
	var best := JourneyBook.record(next, ch.level_at(1), {"completed": true, "score": 18, "perfects": 6, "streak": 6})
	check(s.commit(next), "commit flawless")
	check_eq(best.stars, 3, "flawless = three stars")
	check(best.first_clear and best.next_unlocked and best.next_level == "sarajevo_02", "first clear unlocks level 2")
	check_eq(best.new_stars, [0, 1, 2] as Array[int], "all three stars are new")

	next = s.state.duplicate(true)
	var worse := JourneyBook.record(next, ch.level_at(1), {"completed": true, "score": 6, "perfects": 0, "streak": 0})
	check(s.commit(next), "commit worse run")
	check_eq(worse.stars, 3, "a worse run never removes stars")
	check(worse.new_stars.is_empty() and not worse.first_clear and not worse.new_record, "nothing new on a worse run")
	check_eq(worse.best, 18, "best score kept")

	s = _ledger()
	var j2: Dictionary = s.state.journey
	check_eq(JourneyBook.stars(j2, "sarajevo_01"), 3, "stars survive reload")
	check_eq(int(JourneyBook.entry(j2, "sarajevo_01").plays), 3, "plays counted")
	check_eq(int(JourneyBook.entry(j2, "sarajevo_01").clears), 2, "clears counted")
	check(JourneyBook.is_unlocked(j2, ch.level_at(2)) and not JourneyBook.is_unlocked(j2, ch.level_at(3)), "unlock chain survives reload")
	check_eq(JourneyBook.current_level(j2, ch), ch.level_at(2), "you are at level 2")
	check_eq(JourneyBook.chapter_stars(j2, ch), 3, "chapter star total")


func test_chapters_open_in_travel_order() -> void:
	var s := _ledger()
	var j: Dictionary = s.state.journey
	var sar := JourneyCatalog.chapter("sarajevo")
	var ist := JourneyCatalog.chapter("istanbul")
	var par := JourneyCatalog.chapter("paris")
	check(JourneyBook.is_chapter_open(j, sar), "Sarajevo open from the start")
	check(not JourneyBook.is_chapter_open(j, ist), "Istanbul locked on a fresh save")
	check(not JourneyBook.is_chapter_open(j, par), "Paris locked on a fresh save")
	check(not JourneyBook.is_unlocked(j, ist.level_at(1)), "Istanbul level 1 is locked")
	check_eq(JourneyBook.current_level(j, ist), ist.level_at(1), "a locked chapter points at level 1")
	check_eq(JourneyBook.total_levels(), 60, "60 levels total")
	check_eq(JourneyBook.total_max_stars(), 180, "180 stars available")
	check_eq(JourneyBook.total_cleared(j), 0, "no levels cleared on a fresh save")
	check_eq(JourneyBook.total_stars(j), 0, "no stars on a fresh save")

	var next := s.state.duplicate(true)
	for level in sar.levels:
		JourneyBook.record(next, level, {"completed": true, "score": level.jump_count(), "perfects": 0, "streak": 0})
	check(s.commit(next), "commit Sarajevo clear")
	check(JourneyBook.chapter_cleared(s.state.journey, sar), "Sarajevo chapter cleared")
	check(not JourneyBook.chapter_cleared(s.state.journey, ist), "Istanbul chapter not cleared")
	check(JourneyBook.is_chapter_open(s.state.journey, ist), "Istanbul opens after Sarajevo")
	check(not JourneyBook.is_chapter_open(s.state.journey, par), "Paris still locked")
	check(JourneyBook.is_unlocked(s.state.journey, ist.level_at(1)), "Istanbul level 1 unlocked")
	check_eq(JourneyBook.current_level(s.state.journey, ist), ist.level_at(1), "Istanbul starts at level 1")
	check_eq(JourneyBook.total_cleared(s.state.journey), 20, "20 levels cleared")
	check_eq(JourneyBook.total_stars(s.state.journey), 20, "plain clears earn one star each")

	next = s.state.duplicate(true)
	for level in ist.levels:
		JourneyBook.record(next, level, {"completed": true, "score": level.jump_count(), "perfects": 0, "streak": 0})
	check(s.commit(next), "commit Istanbul clear")
	check(JourneyBook.is_chapter_open(s.state.journey, par), "Paris opens after Istanbul")
	check(JourneyBook.is_unlocked(s.state.journey, par.level_at(1)), "Paris level 1 unlocked")
	check_eq(JourneyBook.total_cleared(s.state.journey), 40, "40 levels cleared")


func test_each_finale_awards_its_postcard_exactly_once() -> void:
	var s := _ledger()
	var next := s.state.duplicate(true)
	for city: String in JourneyCatalog.CITY_ORDER:
		var finale := JourneyCatalog.chapter(city).level_at(20)
		var r := JourneyBook.record(next, finale, {"completed": false, "score": 9, "perfects": 3, "streak": 3})
		check_eq(r.postcard, "", "%s: no postcard for a fall" % city)
		r = JourneyBook.record(next, finale, {"completed": true, "score": 12, "perfects": 1, "streak": 1})
		check_eq(r.postcard, city + "_letter", "%s: postcard on first completion" % city)
		r = JourneyBook.record(next, finale, {"completed": true, "score": 29, "perfects": 10, "streak": 10})
		check_eq(r.postcard, "", "%s: postcard is not awarded twice" % city)
	check(s.commit(next), "commit")
	s = _ledger()
	for city: String in JourneyCatalog.CITY_ORDER:
		check(JourneyBook.has_postcard(s.state.journey, city + "_letter"), "%s postcard persists" % city)
	check_eq(s.state.journey.postcards.size(), 3, "three postcard entries")


func test_existing_saves_without_journey_load_unchanged() -> void:
	# A pre-Journey (version 2) ledger: write it exactly as the old build did.
	var s := _ledger()
	var run := s.reserve_run()
	check_eq(s.settle(run, 40), 40)
	check(s.choose("cat", "orange", true), "buy a cat")
	var old := s.state.duplicate(true)
	old.erase("journey")
	old.revision = int(old.revision) + 1
	var payload := JSON.stringify(old)
	var f := FileAccess.open(TEST_PATH + "." + str(int(old.revision) % 2), FileAccess.WRITE)
	f.store_string(JSON.stringify({"payload": payload, "checksum": payload.sha256_text()}))
	f.close()
	s = _ledger()
	check(s.available, "old save stays available")
	check_eq(int(s.state.revision), int(old.revision), "newest old snapshot chosen")
	check_eq(int(s.state.coins), 40 - CollectionCatalog.price("cat", "orange"), "coins untouched")
	check_eq(s.chosen("cat"), "orange", "selection untouched")
	check_eq(s.state.journey, JourneyBook.empty(), "journey starts empty")
	check_eq(int(s.state.version), 2, "schema version unchanged")


func test_journey_progress_survives_a_ledger_write_that_ignores_it() -> void:
	# Older builds keep unknown keys: they duplicate the whole state on write.
	var s := _ledger()
	var next := s.state.duplicate(true)
	JourneyBook.record(next, _sarajevo().level_at(1), {"completed": true, "score": 9, "perfects": 3, "streak": 3})
	check(s.commit(next), "commit journey")
	var run := s.reserve_run()
	s.finish(run, {"mode": "endless", "roofs": 6, "perfects": 1, "ended": "fall", "city": "sarajevo"}, 1000)
	s = _ledger()
	check(JourneyBook.is_cleared(s.state.journey, "sarajevo_01"), "journey kept across other modes' writes")


func test_sanitize_drops_only_malformed_entries() -> void:
	var raw := {
		"levels": {
			"sarajevo_01": {"stars": 15, "best": 9, "perfects": 3, "clears": 1, "plays": 2},
			"sarajevo_02": {"stars": "3", "best": 1},
			"sarajevo_03": {"stars": 1, "best": -4},
			"sarajevo_04": "nonsense",
		},
		"postcards": ["sarajevo_letter", "sarajevo_letter", "istanbul_letter", "paris_letter", "forged", 7],
	}
	var clean := JourneyBook.sanitize(raw)
	check_eq(clean.levels.keys(), ["sarajevo_01"], "only the valid entry survives")
	check_eq(int(clean.levels.sarajevo_01.stars), 7, "star mask clamps to three stars")
	check_eq(clean.postcards, ["sarajevo_letter", "istanbul_letter", "paris_letter"], "unknown and duplicate postcards dropped")
	check_eq(JourneyBook.sanitize("garbage"), JourneyBook.empty(), "garbage becomes empty")
	check_eq(JourneyBook.sanitize(null), JourneyBook.empty(), "missing becomes empty")


func test_between_the_minarets_alternates_short_and_long() -> void:
	var level := _sarajevo().level_at(4)
	var roofs := RouteManager.new(level.route).roofs
	var d: Array[float] = []
	for i in range(1, roofs.size()):
		d.append(roofs[i - 1].landing_center.distance_to(roofs[i].landing_center))
	for i in range(1, d.size()):
		# Every jump flips between a short hop and a long leap.
		check((d[i] > d[i - 1]) == (i % 2 == 1), "jump %d (%.2f) alternates after %.2f" % [i + 1, d[i], d[i - 1]])
		check(absf(d[i] - d[i - 1]) >= 1.2, "jump %d differs clearly from the last (%.2f vs %.2f)" % [i + 1, d[i], d[i - 1]])


func test_every_level_has_its_own_atmosphere() -> void:
	var moods := {}
	var landmarks := {}
	var motes := {}
	for level in JourneyCatalog.all_levels():
		var atm := level.atmosphere
		if not check(atm != null, "%s has an atmosphere" % level.id):
			continue
		check(not moods.has(atm.mood), "%s mood %s is unique" % [level.id, atm.mood])
		moods[atm.mood] = true
		landmarks[atm.landmark] = true
		motes[atm.motes] = true
		# The light may tint the world, never hide it: rooftops stay readable.
		var g := atm.world_grade
		check(minf(g.r, minf(g.g, g.b)) >= 0.78 and maxf(g.r, maxf(g.g, g.b)) <= 1.15 and is_equal_approx(g.a, 1.0), "%s world grade stays gentle" % level.id)
		check(atm.mote_count <= 40, "%s keeps ambient motes light" % level.id)
		if level.number == 20:
			check_eq(atm.destination, JourneyAtmosphere.Destination.LETTER, "%s finale ends at a letter" % level.id)
		else:
			check_eq(atm.destination, JourneyAtmosphere.Destination.LANTERN, "%s ends at a lantern" % level.id)
	var ch := _sarajevo()
	check(ch.level_at(3).atmosphere.celestial_scale > 1.2, "Golden Hour has the big low sun")
	check(ch.level_at(4).atmosphere.landmark == JourneyAtmosphere.Landmark.MINARETS, "Between the Minarets shows minarets")
	check_eq(ch.level_at(5).atmosphere.mood, "lanterns", "Sarajevo 5 is Lanterns over Baščaršija")
	check_eq(ch.level_at(20).atmosphere.celestial, JourneyAtmosphere.Celestial.MOON, "the finale is an evening under the moon")
	check_eq(ch.level_at(20).atmosphere.landmark, JourneyAtmosphere.Landmark.SEBILJ, "the finale shows the Sebilj")
	check_eq(ch.level_at(20).atmosphere.mood, "farewell", "the finale has its own farewell mood")
	for landmark: int in [JourneyAtmosphere.Landmark.HAGIA, JourneyAtmosphere.Landmark.GALATA, JourneyAtmosphere.Landmark.EIFFEL, JourneyAtmosphere.Landmark.SACRE_COEUR, JourneyAtmosphere.Landmark.NOTRE_DAME]:
		check(landmarks.has(landmark), "landmark %d appears somewhere in the Journey" % landmark)
	for mote: int in [JourneyAtmosphere.Motes.SNOW, JourneyAtmosphere.Motes.LEAVES, JourneyAtmosphere.Motes.RAIN]:
		check(motes.has(mote), "motes %d appear somewhere in the Journey" % mote)


func test_above_the_mahala_is_all_traditional_houses() -> void:
	var level := _sarajevo().level_at(2)
	for i in level.route.steps.size():
		check(level.facade_for(i) != 0, "Above the Mahala step %d has a traditional façade" % i)


func test_postcards_are_complete_data() -> void:
	for id: String in JourneyCatalog.POSTCARDS:
		var def := JourneyCatalog.postcard(id)
		if not check(def != null and def.id == id, "postcard %s loads" % id):
			continue
		check(JourneyCatalog.CITY_ORDER.has(def.city), "%s belongs to a Journey city" % id)
		for key in [def.greeting_key, def.city_key, def.title_key, def.letter_key, def.from_key, def.postmark_key]:
			check(Loc.t(key) != key, "%s has text for %s" % [id, key])
	for level in JourneyCatalog.all_levels():
		check(Loc.t("journal.memory.%s" % level.id) != "journal.memory.%s" % level.id, "%s has a journal memory" % level.id)


func test_bosnian_covers_every_journey_string() -> void:
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json"))
	var bs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/bs.json"))
	for key: String in en:
		if key.begins_with("journey.") or key.begins_with("journal.") or key.begins_with("postcard.") or key.begins_with("hud.goal."):
			check(bs.has(key), "Bosnian has %s" % key)
