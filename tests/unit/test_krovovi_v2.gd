extends TestCase
## Deterministic unit tests for KROVOVI 2.0:
##   - All 5 Sarajevo 2.0 levels validate cleanly against live jump_tuning.tres
##   - Branch convergence geometry, zero overlaps, collectible safe bounds
##   - RoofFlow state transitions, graceful cool-down, radiant tier, and fall reset
##   - V2Objective evaluation across all 7 objective kinds
##   - V2Book isolated persistence, exact-once keepsakes, cat naming, and
##     backward-compatible ProgressionStore two-slot migration
##   - EN/BS localization parity for all v2.* keys

var tuning: JumpTuning


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres") as JumpTuning


func test_all_five_sarajevo_v2_levels_validate_against_live_tuning() -> void:
	var levels := V2Catalog.all_levels()
	check_eq(levels.size(), 5, "Sarajevo 2.0 chapter must contain 5 levels")
	for lv in levels:
		var warnings := lv.validate(tuning)
		check(warnings.is_empty(), "%s validation warnings: %s" % [lv.id, "; ".join(warnings)])
		check(lv.jump_count() >= 5 and lv.jump_count() <= 9, "%s jump count (%d) stays in concise 5..9 window" % [lv.id, lv.jump_count()])
		check(lv.atmosphere != null, "%s has atmosphere" % lv.id)
		check(V2Catalog.KEEPSAKES.has(lv.keepsake_id), "%s has registered keepsake" % lv.id)


func test_level_4_and_5_branch_geometry_is_orthogonal_and_convergent() -> void:
	for lid in ["v2_sarajevo_04", "v2_sarajevo_05"]:
		var lv := V2Catalog.level(lid)
		check(lv.total_branches() >= 1, "%s has at least one branch fork" % lid)
		var layout := lv.build_layout()
		var primary: Array[RooftopGeometry] = layout.primary
		var alt: Dictionary = layout.alt
		for step_i: int in alt.keys():
			var prev_g := primary[step_i - 1]
			var pri_g := primary[step_i]
			var alt_g: RooftopGeometry = alt[step_i]
			var conv_g := primary[step_i + 1]
			# Verify diamond convergence: pri -> conv and alt -> conv are both pure cardinal jumps.
			var d_pri := conv_g.center - pri_g.center
			var d_alt := conv_g.center - alt_g.center
			check(absf(d_pri.x) < 0.001 or absf(d_pri.y) < 0.001, "%s step %d primary converges cardinally" % [lid, step_i])
			check(absf(d_alt.x) < 0.001 or absf(d_alt.y) < 0.001, "%s step %d alt converges cardinally" % [lid, step_i])
			# Verify origin -> pri and origin -> alt are orthogonal.
			var v1 := (pri_g.center - prev_g.center).normalized()
			var v2 := (alt_g.center - prev_g.center).normalized()
			check_almost(v1.dot(v2), 0.0, 0.001, "%s step %d branches are orthogonal" % [lid, step_i])


func test_roof_flow_transitions_and_resets() -> void:
	var flow := RoofFlow.new()
	check_eq(flow.tier, 0, "starts calm")
	check(not flow.is_active(), "not active initially")

	var e1 := flow.register_landing(true)
	check_eq(flow.streak, 1)
	check_eq(flow.tier, 1)
	check_eq(int(e1.surge_bonus), 0)

	var e2 := flow.register_landing(true)
	check_eq(flow.streak, 2)
	check_eq(flow.tier, 2)
	check(not bool(e2.just_activated), "not yet activated at 2")

	var e3 := flow.register_landing(true)
	check_eq(flow.streak, 3)
	check_eq(flow.tier, 3)
	check(flow.is_active(), "Roof Flow activates at 3 consecutive Perfects")
	check(bool(e3.just_activated), "just_activated fires once at threshold")
	check_eq(int(e3.surge_bonus), 2)
	check_eq(flow.activations, 1)

	flow.register_landing(true) # 4
	var e5 := flow.register_landing(true) # 5 -> Radiant
	check_eq(flow.tier, 4)
	check(flow.is_radiant(), "Radiant Flow at 5 Perfects")
	check(bool(e5.just_radiant), "just_radiant fires at 5")
	check_eq(int(e5.surge_bonus), 3)

	# Normal landing from active Flow gracefully steps down to Warm (1), not instant wipe.
	var cool := flow.register_landing(false)
	check(bool(cool.cooled_down), "active Flow cools down cleanly")
	check_eq(flow.streak, 1)
	check_eq(flow.tier, 1)

	# Second Normal landing drops to Calm (0).
	flow.register_landing(false)
	check_eq(flow.streak, 0)
	check_eq(flow.tier, 0)

	# Rebuild and test fall reset.
	for _i in 3:
		flow.register_landing(true)
	check(flow.is_active(), "flow active before fall")
	flow.register_fall()
	check_eq(flow.streak, 0, "fall wipes streak")
	check_eq(flow.tier, 0, "fall wipes tier")
	check_eq(flow.peak_streak, 5, "peak streak retained for run summary")


func test_v2_objectives_evaluate_all_seven_kinds() -> void:
	var run := {
		"completed": true, "score": 20, "perfects": 4,
		"collectibles": 3, "peak_flow_streak": 3, "branches_taken": 2, "lanterns_lit": 5,
	}
	check(V2Objective.new(V2Objective.Kind.COMPLETE, 0).is_met(run), "COMPLETE met")
	check(V2Objective.new(V2Objective.Kind.SCORE_AT_LEAST, 20).is_met(run), "SCORE met")
	check(not V2Objective.new(V2Objective.Kind.SCORE_AT_LEAST, 21).is_met(run), "SCORE unmet")
	check(V2Objective.new(V2Objective.Kind.PERFECTS_AT_LEAST, 4).is_met(run), "PERFECTS met")
	check(V2Objective.new(V2Objective.Kind.COLLECT_AT_LEAST, 3).is_met(run), "COLLECT met")
	check(V2Objective.new(V2Objective.Kind.FLOW_STREAK_AT_LEAST, 3).is_met(run), "FLOW met")
	check(V2Objective.new(V2Objective.Kind.BRANCH_TAKEN, 2).is_met(run), "BRANCH met")
	check(V2Objective.new(V2Objective.Kind.LANTERNS_LIT, 5).is_met(run), "LANTERNS met")
	# Incomplete run never earns stars.
	var failed := run.duplicate()
	failed["completed"] = false
	check(not V2Objective.new(V2Objective.Kind.LANTERNS_LIT, 5).is_met(failed), "incomplete run cannot earn star")


func test_v2_book_isolation_and_keepsake_idempotency() -> void:
	var store := ProgressionStore.new()
	store.path = "user://test_v2_book_isolated"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(store.path + slot)
	store.read()

	# Seed legacy Journey + coins to verify KROVOVI 2.0 leaves them untouched.
	var state := store.state.duplicate(true)
	state["coins"] = 77
	JourneyBook.record(state, JourneyCatalog.level("sarajevo_01"), {"completed": true, "score": 12, "perfects": 3, "streak": 2})
	check(store.commit(state), "commit legacy seed")

	var lv1 := V2Catalog.level("v2_sarajevo_01")
	var lv2 := V2Catalog.level("v2_sarajevo_02")
	check(V2Book.is_unlocked(store.state.krovovi2, lv1), "V2 level 1 starts unlocked")
	check(not V2Book.is_unlocked(store.state.krovovi2, lv2), "V2 level 2 starts locked")

	var next := store.state.duplicate(true)
	var r1 := V2Book.record(next, lv1, {"completed": true, "score": 11, "perfects": 3, "jumps": 5, "peak_flow_streak": 3})
	check(store.commit(next), "commit V2 run")
	check_eq(int(r1.stars), 3, "3 stars earned on strong Lv1 clear")
	check_eq(str(r1.new_keepsake), "warm_tile", "keepsake awarded on first clear")
	check(V2Book.is_unlocked(store.state.krovovi2, lv2), "V2 level 2 unlocked after clearing Lv1")

	# Re-clearing Lv1 must NOT duplicate keepsake.
	var next2 := store.state.duplicate(true)
	var r2 := V2Book.record(next2, lv1, {"completed": true, "score": 14, "perfects": 5, "jumps": 5, "peak_flow_streak": 5})
	check(store.commit(next2), "commit V2 replay")
	check_eq(str(r2.new_keepsake), "", "keepsake awarded exactly once")
	check_eq((store.state.krovovi2.keepsakes as Array).size(), 1, "keepsake list has no duplicates")

	# Cat name sanitization & persistence across reload.
	var next3 := store.state.duplicate(true)
	next3.krovovi2["cat_name"] = V2Book.sanitize_cat_name("  Ćiro\nTheCat1234567890  ")
	check(store.commit(next3), "commit cat name")
	store.read()
	check(V2Book.cat_name(store.state.krovovi2).length() <= V2Book.MAX_NAME_LEN, "cat name capped cleanly")
	check(V2Book.cat_name(store.state.krovovi2).begins_with("Ćiro"), "Bosnian diacritics preserved")

	# Verify legacy Journey & coins completely untouched!
	check_eq(int(store.state.coins), 77, "legacy coins untouched")
	check_eq(JourneyBook.stars(store.state.journey, "sarajevo_01"), 3, "legacy Journey untouched")

	# Verify backward-compatible loading of a pre-2.0 save without krovovi2 key.
	var legacy_state := store.state.duplicate(true)
	legacy_state.erase("krovovi2")
	check(store.commit(legacy_state), "commit legacy save without krovovi2")
	store.read()
	check(store.state.has("krovovi2"), "pre-2.0 save gains clean default krovovi2 section")
	check_eq(V2Book.cat_name(store.state.krovovi2), V2Book.DEFAULT_CAT_NAME)

	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(store.path + slot)


func test_v2_localization_en_bs_parity() -> void:
	var en_raw := JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json")) as Dictionary
	var bs_raw := JSON.parse_string(FileAccess.get_file_as_string("res://localization/bs.json")) as Dictionary
	check(en_raw != null and bs_raw != null, "both locale JSON files parse cleanly")
	var v2_keys := 0
	for k: String in en_raw.keys():
		if k.begins_with("v2."):
			v2_keys += 1
			check(bs_raw.has(k), "bs.json missing key: " + k)
			check(not str(en_raw[k]).is_empty(), "en.json empty value: " + k)
			check(not str(bs_raw.get(k, "")).is_empty(), "bs.json empty value: " + k)
	for k: String in bs_raw.keys():
		if k.begins_with("v2."):
			check(en_raw.has(k), "en.json missing key: " + k)
	check(v2_keys >= 60, "expected >= 60 localized v2.* keys, got %d" % v2_keys)
