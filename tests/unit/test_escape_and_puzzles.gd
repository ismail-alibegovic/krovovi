extends TestCase
## Deterministic unit & Monte Carlo fairness tests for Rooftop Escape (Flow & Rush)
## and the evolved 5 Sarajevo Rooftop Puzzles.


func test_escape_flow_and_rush_curves_and_fairness_margin() -> void:
	var tuning := load("res://resources/tuning/jump_tuning.tres") as JumpTuning
	var wide := load("res://resources/rooftops/terracotta_wide.tres") as RooftopDef
	var a := RooftopGeometry.new(wide, Vector2.ZERO, 0, 0.0)
	var b := RooftopGeometry.new(wide, Vector2(4.6, 0.0), 1, 0.25)

	# Roof 0 is calm & stable (deadline == INF) in both variants.
	check(is_inf(EscapeRules.compute_deadline(0, a, b, tuning, EscapeRules.Variant.FLOW)), "Flow Roof 0 is stable")
	check(is_inf(EscapeRules.compute_deadline(0, a, b, tuning, EscapeRules.Variant.RUSH)), "Rush Roof 0 is stable")

	# Early deadlines start welcoming (~3.2..3.65 s) and tighten cleanly with step index.
	var flow_1 := EscapeRules.compute_deadline(1, a, b, tuning, EscapeRules.Variant.FLOW)
	var flow_30 := EscapeRules.compute_deadline(30, a, b, tuning, EscapeRules.Variant.FLOW)
	var rush_1 := EscapeRules.compute_deadline(1, a, b, tuning, EscapeRules.Variant.RUSH)
	var rush_25 := EscapeRules.compute_deadline(25, a, b, tuning, EscapeRules.Variant.RUSH)

	check(flow_1 >= 3.4 and flow_1 <= 3.8, "Flow early deadline starts welcoming (~3.65s)")
	check(flow_30 < flow_1 and flow_30 >= 2.0, "Flow escalates down toward ~2.15s")
	check(rush_1 < flow_1 and rush_1 >= 3.0, "Rush starts faster than Flow yet fair")
	check(rush_25 < flow_30 and rush_25 >= 1.65, "Rush escalates faster than Flow")

	# Active Roof Flow (tier >= 3) grants a subtle poise breath.
	var flow_30_poise := EscapeRules.compute_deadline(30, a, b, tuning, EscapeRules.Variant.FLOW, 3)
	check(flow_30_poise > flow_30, "Active Roof Flow grants poise breath")

	# Warning stage progression 0 -> 1 -> 2 -> 3.
	check(EscapeRules.warning_stage(0.10) == 0, "Stage 0 at 10% urgency")
	check(EscapeRules.warning_stage(0.50) == 1, "Stage 1 at 50% urgency")
	check(EscapeRules.warning_stage(0.80) == 2, "Stage 2 at 80% urgency")
	check(EscapeRules.warning_stage(1.00) == 3, "Stage 3 at 100% urgency")


func test_escape_ten_thousand_procedural_jumps_are_fair() -> void:
	var tuning := load("res://resources/tuning/jump_tuning.tres") as JumpTuning
	var total_simulated := 0
	var unfair_count := 0
	var elev_changes := 0
	var width_variants := {}
	var short_gaps := 0
	var long_gaps := 0

	# 20 seeds × 250 steps × 2 variants (Flow + Rush) = 10,000 simulated Escape jumps!
	for variant in [EscapeRules.Variant.FLOW, EscapeRules.Variant.RUSH]:
		var margin := float(EscapeRules.profile(variant).reaction_margin)
		for seed_i in range(1, 21):
			var c := EscapeCourse.new(seed_i * 7919 + 137, variant)
			var prev := c.first()
			for _step in range(250):
				var nxt := c.next(prev, tuning)
				total_simulated += 1
				if nxt == null:
					unfair_count += 1
					break
				if not EndlessCourse.has_safe_window(prev, nxt, tuning):
					unfair_count += 1
				if not EscapeRules.is_fair_transition(nxt.step_index, prev, nxt, tuning, variant):
					unfair_count += 1
				var deadline := EscapeRules.compute_deadline(nxt.step_index, prev, nxt, tuning, variant, 0)
				var worst_charge := EscapeRules.worst_case_charge_time(prev, nxt, tuning)
				if deadline < worst_charge + margin - 0.001:
					unfair_count += 1
				if absf(nxt.elevation - prev.elevation) > 0.15:
					elev_changes += 1
				width_variants[int(round(nxt.def.width * 10.0))] = true
				var dist := prev.landing_center.distance_to(nxt.landing_center)
				if dist < 4.9:
					short_gaps += 1
				elif dist > 5.4:
					long_gaps += 1
				prev = nxt

	check(total_simulated == 10000, "Simulated exactly 10,000 procedural Escape jumps")
	check(unfair_count == 0, "Zero unfair or impossible transitions across 10,000 simulated jumps")
	check(elev_changes > 2500, "Escape varies rooftop elevation substantially across runs")
	check(width_variants.size() >= 6, "Escape varies rooftop widths across runs")
	check(short_gaps > 1000 and long_gaps > 1000, "Escape mixes short-snap and long-arc jumps rather than stretching all gaps")


func test_escape_book_isolation_and_assisted_separation() -> void:
	var store := ProgressionStore.new()
	store.path = "user://krovovi_escape_unit_test"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(store.path + slot)
	store.read()

	var legacy_before := Save.best_score("endless")
	var next := store.state.duplicate(true)
	var r1 := EscapeBook.record(next, EscapeRules.ROUTE_FLOW, 28, 14, false)
	var r2 := EscapeBook.record(next, EscapeRules.ROUTE_RUSH, 19, 10, false)
	var r3 := EscapeBook.record(next, EscapeRules.ROUTE_FLOW, 42, 22, true)
	check(bool(r1.new_record) and int(r1.best) == 28, "Regular Flow best recorded")
	check(bool(r2.new_record) and int(r2.best) == 19, "Regular Rush best recorded separately")
	check(bool(r3.new_record) and bool(r3.assisted) and int(r3.best) == 42, "Assisted Flow score recorded separately")
	check(store.commit(next), "EscapeBook commits cleanly through checksummed two-slot ledger")

	var reloaded := ProgressionStore.new()
	reloaded.path = store.path
	reloaded.read()
	var eb := EscapeBook.sanitize(reloaded.state.get(EscapeBook.KEY))
	check(EscapeBook.best_score(eb, EscapeRules.ROUTE_FLOW, false) == 28, "Regular Flow best unaffected by assisted score")
	check(EscapeBook.best_score(eb, EscapeRules.ROUTE_FLOW, true) == 42, "Assisted Flow best persisted independently")
	check(EscapeBook.best_score(eb, EscapeRules.ROUTE_RUSH, false) == 19, "Regular Rush best persisted independently")
	check(EscapeBook.best_roofs(eb, EscapeRules.ROUTE_FLOW) == 14, "Assisted run does not overwrite unassisted roof record")
	check(Save.best_score("endless") == legacy_before, "Legacy Endless Save untouched by EscapeBook")

	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(store.path + slot)


func test_five_sarajevo_puzzles_have_distinct_decisions_and_no_softlocks() -> void:
	var tuning := load("res://resources/tuning/jump_tuning.tres") as JumpTuning
	var levels := V2Catalog.all_levels()
	check(levels.size() == 5, "Exactly 5 Sarajevo Rooftop Puzzle levels")
	for lv in levels:
		var warns := lv.validate(tuning)
		check(warns.is_empty(), "%s passes full tuning, overlap & bounds validation (%s)" % [lv.id, ", ".join(warns)])
		# Every fork converges cleanly on the very next primary step -> zero soft-locks.
		for si in lv.steps.size():
			if lv.steps[si].has_branch:
				check(si + 1 < lv.steps.size(), "%s fork at step %d converges to a destination step" % [lv.id, si])

	# Verify puzzle-specific decision architecture:
	var lv2 := V2Catalog.level("v2_sarajevo_02")
	check(lv2.total_branches() == 1 and lv2.total_collectibles() == 2, "Lv2 The Hidden Charm has 1 converging fork and 2 charms")
	var lv3 := V2Catalog.level("v2_sarajevo_03")
	check(lv3.total_branches() == 1, "Lv3 Above the Mahala has vertical Low/High sequence fork")
	var lv4 := V2Catalog.level("v2_sarajevo_04")
	check(lv4.total_branches() == 2 and lv4.total_collectibles() == 3, "Lv4 The Missing Pieces has 2 forks and 3 scattered charms")
	var lv5 := V2Catalog.level("v2_sarajevo_05")
	check(lv5.total_branches() == 2 and lv5.total_lanterns() == 5 and lv5.sebilj_finale, "Lv5 Light of Baščaršija has 2 lantern forks, 5 lanterns, and Sebilj finale")
	var direct_lanterns := 0
	for s in lv5.steps:
		if s.has_lantern and not s.lantern_on_alt:
			direct_lanterns += 1
	check(direct_lanterns == 3, "Lv5 direct path lights 3 lanterns while route detours unlock 4 and 5 lanterns")
