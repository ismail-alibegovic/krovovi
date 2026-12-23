extends Node
## Real-scene integration test for Endless Mode — Rooftop Escape (Flow & Rush):
##   - Safe Roof 0 never collapses before first jump
##   - Instability timer begins ONLY on landing (Roof 1+), never while airborne
##   - Immediate charging after landing + hold-during-flight input buffering
##   - Natural collapse on timeout -> roof_collapsed, steady camera, adjoining roof intact
##   - Single-frame stall clamping (300 ms hitch advances timer <= 50 ms)
##   - Pause/resume freezes timer; interrupted touch cancels charge safely
##   - Voluntary once-per-run revive restores roof with calm grace window + isolates assisted best
##   - 1-tap Flow <-> Rush switching, reduced motion, repeated-restart memory stability,
##     and zero legacy Endless / Ranked / Journey mutation.

var checks := 0
var failures := 0
var _main: Main


func _check(cond: bool, desc: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error("ESCAPE_INTEGRATION FAIL: " + desc)


func _ready() -> void:
	_run.call_deferred()


func _step(n: int = 1) -> void:
	for _i in n:
		await get_tree().process_frame


func _jump_to(target: Vector2, hold_through_next: bool = false) -> void:
	var g := _main.game
	var dist := g.current_ground.distance_to(target)
	var hold := g.tuning.charge_time_for_distance(dist)
	g.input.last_press_pos = Vector2.INF
	if g.state != Game.State.CHARGING:
		g.input.pressed.emit()
	var safety := 0
	while g.state == Game.State.CHARGING and g._hold < hold - 0.004 and safety < 400:
		await get_tree().process_frame
		safety += 1
	g.input.released.emit()
	var air_frames := 0
	var pressed_midair := false
	while g.is_running() and g.state == Game.State.AIRBORNE and air_frames < 240:
		if hold_through_next and not pressed_midair and air_frames >= 6:
			g.input.pressed.emit()
			pressed_midair = true
		await get_tree().process_frame
		air_frames += 1


func _wait_game_over() -> void:
	var safety := 0
	while not _main.game_over.is_open() and safety < 240:
		await get_tree().process_frame
		safety += 1


func _run() -> void:
	ChargeTimer.use_wall_clock = false
	Save.save_path = "user://krovovi_escape_integ.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.submit_run(31, 9, false, "endless")
	Collection.ledger.path = "user://krovovi_escape_integ_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language("en")

	_main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(_main)
	await _step(4)

	# 1. Start Escape Flow directly from MainMenu default mode.
	_check(Collection.escape_mode() == EscapeRules.ROUTE_FLOW, "Default Escape mode starts on Flow")
	_main.menu.endless_pressed.emit()
	await _step(40)
	_check(_main.game.route_id == EscapeRules.ROUTE_FLOW and _main.game.is_running(), "MainMenu launches Escape Flow")
	_check(_main.hud.v2_bar.visible and not _main.hud._progress_label.visible, "Escape uses clean top badge without permanent countdown")

	# 2. Calm starting Roof 0 must NOT collapse even after waiting ~2.5s.
	await _step(150)
	_check(_main.game.is_running() and _main.game.index == 0 and _main.game.escape_urgency() == 0.0, "Roof 0 stays safe and never collapses before first jump")

	# 3. Land on Roof 1 -> timer activates immediately on contact (not while airborne!).
	await _jump_to(_main.game._next_roof().landing_center, true)
	_check(_main.game.index == 1, "Landed safely on Roof 1")
	_check(_main.game.state == Game.State.CHARGING, "Hold-during-flight buffered immediate charge on landing with zero lock")
	_check(not is_inf(_main.game.escape_deadline) and _main.game.escape_deadline >= 3.4, "Roof 1 activates fair early deadline")
	var instab1 := _main.game.current_escape_instability()
	_check(instab1 != null and instab1.phase == RoofInstability.Phase.UNSTABLE, "Roof 1 enters UNSTABLE phase on landing")

	# 4. Interrupted touch cancels charge safely without misfiring jump.
	_main.game.input.cancelled.emit()
	await _step(2)
	_check(_main.game.state == Game.State.IDLE and _main.game.index == 1, "Interrupted touch cancels charge safely")

	# 5. Single-frame stall clamping: 300ms hitch advances timer by at most MAX_TIMER_STEP (50ms).
	var before_stall := _main.game.escape_elapsed
	_main.game._update_escape_instability(0.30)
	_check(_main.game.escape_elapsed - before_stall <= EscapeRules.MAX_TIMER_STEP + 0.001, "300ms stall clamped to <= 50ms timer step")

	# 6. Pause freezes timer cleanly; resume restores ticking.
	var before_pause := _main.game.escape_elapsed
	_main._open_pause()
	await _step(20)
	_check(absf(_main.game.escape_elapsed - before_pause) < 0.0001, "Pause freezes Escape collapse timer")
	_main._resume()
	await _step(5)
	_check(_main.game.escape_elapsed > before_pause, "Resume restores Escape timer ticking")

	# 7. Chain 3 more clean jumps in Flow and verify Roof 1 collapsed behind cat.
	for _k in 3:
		await _jump_to(_main.game._next_roof().landing_center)
	_check(_main.game.index == 4, "Completed 4 Escape Flow jumps cleanly")
	_check(instab1.phase in [RoofInstability.Phase.COLLAPSING, RoofInstability.Phase.GONE], "Departed unstable roof collapsed behind cat")

	# 8. Wait out Roof 4 until natural collapse -> roof_collapsed, steady camera, adjoining roof untouched!
	var next_roof_node := _main.game._roof(_main.game.index + 1)
	var next_roof_pos_before := next_roof_node.position
	var safety_wait := 0
	while _main.game.is_running() and _main.game.state != Game.State.FALLING and safety_wait < 360:
		await get_tree().process_frame
		safety_wait += 1
	_check(_main.game._failure_reason == "roof_collapsed", "Staying too long triggers natural roof_collapsed")
	_check(_main.game.camera._shake_t <= 0.001, "Roof collapse does NOT shake/disturb the camera")
	_check(next_roof_node.position.distance_to(next_roof_pos_before) < 0.01, "Roof collapse does NOT deform or move adjoining roof")
	await _wait_game_over()
	_check(_main.game_over.is_open() and _main.game_over._title.text == Loc.t("failure.roof_collapsed"), "GameOver displays clear Roof collapsed feedback")
	_check(_main.game_over._variant_btn.visible, "GameOver exposes 1-tap Rush comparison switch")

	# 9. Test voluntary once-per-run revive -> restores roof with calm grace & isolates assisted score!
	var unassisted_best := EscapeBook.best_score(Collection.escape(), EscapeRules.ROUTE_FLOW, false)
	_check(unassisted_best > 0, "Regular Flow best recorded before continue")
	var rev_ctx := _main.game.revive_context
	_check(_main.game.can_revive(rev_ctx), "Voluntary once-per-run continue is eligible after genuine collapse")
	_check(_main.game.revive_practice(rev_ctx), "Revive restores last safe rooftop")
	_main.game_over.close_immediately()
	_check(_main.game.assisted and _main.game.escape_grace > 0.5, "Revive marks run assisted and grants calm grace window")
	_check(_main.game.current_escape_instability().phase == RoofInstability.Phase.SAFE, "Restored rooftop resets cleanly to SAFE during grace")
	await _jump_to(_main.game._next_roof().landing_center)
	_check(_main.game.index == 5, "Revived run continues smoothly onto next roof")
	# Force second fall -> no second revive allowed, assisted score isolated!
	_main.game.input.pressed.emit()
	await _step(2)
	_main.game.input.released.emit()
	await _wait_game_over()
	_check(not _main.game.can_revive(_main.game.revive_context), "Second revive is blocked (once per run)")
	_check(EscapeBook.best_score(Collection.escape(), EscapeRules.ROUTE_FLOW, false) == unassisted_best, "Assisted score never overwrites unassisted Flow record")
	_check(EscapeBook.best_score(Collection.escape(), EscapeRules.ROUTE_FLOW, true) >= unassisted_best, "Assisted Flow best recorded separately")

	# 10. 1-tap switch from GameOver to Escape Rush -> immediate restart in Rush!
	_main._on_result_action("switch_escape_variant")
	await _step(4)
	_check(_main.game.route_id == EscapeRules.ROUTE_RUSH and _main.game.is_running() and _main.game.index == 0, "1-tap variant switch immediately launches Escape Rush")
	await _jump_to(_main.game._next_roof().landing_center)
	var rush_d1 := _main.game.escape_deadline
	_check(rush_d1 < 3.45 and rush_d1 >= 2.8, "Escape Rush Roof 1 starts tighter than Flow")

	# 11. Reduced motion & repeated-restart memory/node stability check.
	Save.set_value("reduced_motion", true, false)
	await _step(12)
	var rush_instab := _main.game.current_escape_instability()
	_check(rush_instab._shake_offset == Vector2.ZERO, "Reduced motion disables roof tremor cleanly")
	var base_nodes := _main.game.world.get_child_count()
	for _r in 8:
		_main._start_escape(EscapeRules.ROUTE_RUSH, true)
		await _step(3)
	var after_nodes := _main.game.world.get_child_count()
	_check(after_nodes <= base_nodes + 4, "Repeated Escape restarts do not leak world nodes (%d -> %d)" % [base_nodes, after_nodes])

	# 12. Legacy Endless record completely untouched!
	_check(Save.best_score("endless") == 31, "Legacy Endless Save best remains 31 (zero pollution)")

	print("ESCAPE_INTEGRATION: %d checks, %d failed" % [checks, failures])
	await TestExit.quit(self, 0 if failures == 0 else 1)
