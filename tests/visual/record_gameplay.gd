extends Node
## Deterministic real-rendered gameplay video & visual QA still recorder.
## Driven with Godot's native Movie Maker (`--write-movie <out.avi> --fixed-fps 30`)
## under `xvfb-run` so every frame is genuine rendered gameplay (not mocked slides).
##
## Usage:
##   xvfb-run -a godot --path . --resolution 540x960 --fixed-fps 30 \
##     --write-movie /tmp/escape_flow.avi res://tests/visual/record_gameplay.tscn \
##     -- --scenario=escape_flow --stills=/abs/stills_dir

var _fps := 24.0
var _scenario := "escape_flow"
var _stills_dir := ""
var _main: Main
var _frames_recorded := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			match kv[0]:
				"scenario": _scenario = kv[1]
				"stills": _stills_dir = kv[1]
				"fps": _fps = maxf(10.0, float(kv[1]))
	if _stills_dir != "":
		DirAccess.make_dir_recursive_absolute(_stills_dir)
	_run.call_deferred()


func _process(_delta: float) -> void:
	_frames_recorded += 1


func _wait_frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _wait_sec(sec: float) -> void:
	await _wait_frames(maxi(1, int(round(sec * _fps))))


func _save_still(tag: String) -> void:
	if _stills_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_stills_dir.path_join(tag + ".png"))
		print("RECORD_STILL tag=%s frame=%d size=%dx%d" % [tag, _frames_recorded, img.get_width(), img.get_height()])


func _jump_to(target: Vector2, pre_delay_sec: float = 0.25, offset: Vector2 = Vector2.ZERO, buffer_during_flight: bool = false) -> void:
	var g := _main.game
	if not g.is_running():
		return
	if pre_delay_sec > 0.0 and g.state != Game.State.CHARGING:
		await _wait_sec(pre_delay_sec)
	if not g.is_running() or g.state == Game.State.FALLING:
		return
	var dest := target + offset
	var dist := g.current_ground.distance_to(dest)
	var hold := g.tuning.charge_time_for_distance(dist)
	var already := g._hold if g.state == Game.State.CHARGING else 0.0
	var remaining := maxf(0.04, hold - already)
	var frames := maxi(1, int(round(remaining * _fps)))
	g.input.last_press_pos = Vector2.INF
	if g.state != Game.State.CHARGING:
		g.input.pressed.emit()
	await _wait_frames(frames)
	if not g.is_running() or g.state == Game.State.FALLING:
		return
	g.input.released.emit()
	var safety := 0
	var buffered := false
	while g.is_running() and g.state in [Game.State.AIRBORNE, Game.State.LANDING, Game.State.PERFECT] and safety < 150:
		if buffer_during_flight and not buffered and g.state == Game.State.AIRBORNE and safety == 4:
			g.input.last_press_pos = Vector2.INF
			g.input.pressed.emit()
			buffered = true
		await get_tree().process_frame
		safety += 1


func _short_miss(pre_delay_sec: float = 0.25) -> void:
	var g := _main.game
	if pre_delay_sec > 0.0:
		await _wait_sec(pre_delay_sec)
	g.input.last_press_pos = Vector2.INF
	g.input.pressed.emit()
	await _wait_frames(2)
	g.input.released.emit()


func _wait_game_over(max_frames: int = 180) -> void:
	var s := 0
	while not _main.game_over.is_open() and s < max_frames:
		await get_tree().process_frame
		s += 1


func _wait_v2_result(max_frames: int = 210) -> void:
	var s := 0
	while not _main.v2_result_screen.is_open() and s < max_frames:
		await get_tree().process_frame
		s += 1


func _setup_clean_profile() -> void:
	ChargeTimer.use_wall_clock = false
	var tag := _scenario.md5_text().substr(0, 6)
	Save.save_path = "user://krovovi_rec_%s.cfg" % tag
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", true, false)
	Save.mark_tutorial_done()
	Collection.ledger.path = "user://krovovi_rec_%s_ledger" % tag
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	# Unlock all 5 Sarajevo Rooftop Puzzles so each puzzle scenario can start cleanly.
	var next := Collection.ledger.state.duplicate(true)
	var v2 := V2Book.sanitize(next.get("krovovi2"))
	v2["cat_name"] = "Ćiro"
	next["krovovi2"] = v2
	for lid in V2Catalog.LEVEL_IDS:
		var lv := V2Catalog.level(lid)
		V2Book.record(next, lv, {"completed": true, "score": 10, "perfects": 1, "jumps": lv.jump_count()})
	Collection.ledger.commit(next)
	Loc.set_language("en")


func _run() -> void:
	_setup_clean_profile()
	_main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(_main)
	await _wait_frames(10)

	match _scenario:
		"escape_flow":
			await _record_escape_flow()
		"escape_rush":
			await _record_escape_rush()
		"puzzle_01":
			await _record_puzzle_01()
		"puzzle_02":
			await _record_puzzle_02()
		"puzzle_03":
			await _record_puzzle_03()
		"puzzle_04":
			await _record_puzzle_04()
		"puzzle_05":
			await _record_puzzle_05()
		_:
			push_error("Unknown scenario: " + _scenario)

	var secs := float(_frames_recorded) / _fps
	print("RECORD_DONE scenario=%s frames=%d seconds=%.2f" % [_scenario, _frames_recorded, secs])
	await TestExit.quit(self, 0)


# ---------------------------------------------------------------------------
# 1. ESCAPE FLOW (~70 s): calm start, cracking/tremor, Perfect Roof Flow,
#    natural collapse failure -> GameOver -> Voluntary Continue recovery ->
#    continued escalation -> short-tap failure -> instant zero-fade restart!
# ---------------------------------------------------------------------------
func _record_escape_flow() -> void:
	# Show MainMenu with inline Flow | Rush | Classic switcher & build tag.
	Collection.set_escape_mode(EscapeRules.ROUTE_FLOW)
	_main.menu.refresh()
	await _wait_sec(1.4)
	await _save_still("01_menu_escape_puzzles")

	# Launch Escape Flow with deterministic seed.
	_main.menu.visible = false
	_main._route_id = EscapeRules.ROUTE_FLOW
	_main.hud.visible = true
	_main.hud.endless = true
	_main.hud.reset()
	_main.game.visible = true
	_main.game.start_run(EscapeRules.ROUTE_FLOW, 4242)
	_main.hud.set_best(_main.game._best_at_start)
	_main.hud.set_escape_state(_main.game.escape_snapshot())
	_main.backdrop.set_city(_main.game.city_id)
	_main._sync_city_horizon()
	_main._sync_journey_atmosphere()

	# Demonstrate calm, safe starting Roof 0 (~2.2 s without cracking).
	await _wait_sec(2.2)

	# Roofs 1..8: natural human cadence + visible cracking/chips + Roof Flow!
	var pauses := [0.45, 0.95, 1.35, 0.55, 0.40, 1.55, 0.65, 1.80]
	var offsets := [
		Vector2.ZERO,
		Vector2(0.18, 0.0),
		Vector2.ZERO,
		Vector2.ZERO,
		Vector2.ZERO, # 3rd Perfect -> Roof Flow activates!
		Vector2(-0.22, 0.0),
		Vector2.ZERO,
		Vector2.ZERO,
	]
	for i in pauses.size():
		if i == 5:
			# Wait until Stage 1-2 cracks & chips are clearly visible, snap still!
			await _wait_sec(1.55)
			await _save_still("02_escape_flow_cracking")
			await _jump_to(_main.game._next_roof().landing_center, 0.0, offsets[i], false)
		else:
			await _jump_to(_main.game._next_roof().landing_center, pauses[i], offsets[i], i == 3)

	# Roof 9: let the rooftop naturally crack, shudder, and collapse under the cat!
	var safety := 0
	while _main.game.is_running() and _main.game.state != Game.State.FALLING and safety < 180:
		await get_tree().process_frame
		safety += 1
	print("RECORD_EVENT flow_collapse roof=%d reason=%s dl=%.2f" % [_main.game.index, _main.game._failure_reason, _main.game.escape_deadline])
	await _wait_game_over()
	await _wait_sec(1.2)
	await _save_still("03_escape_flow_collapsed_gameover")

	# Voluntary once-per-run continue: restores Roof 9 cleanly with calm grace!
	var ctx := _main.game.revive_context
	if _main.game.can_revive(ctx):
		_main.game.revive_practice(ctx)
		_main.game_over.close_immediately()
		await _wait_sec(0.8)
		# Chain 5 more rooftops on the revived run!
		for j in 5:
			await _jump_to(_main.game._next_roof().landing_center, 0.70 if j % 2 == 0 else 1.25, Vector2.ZERO, j == 2)

	# Show a genuine short-tap jump miss -> instant zero-fade Play Again restart!
	await _short_miss(0.55)
	await _wait_game_over()
	await _wait_sec(1.1)
	_main._on_result_action("play_again")
	await _wait_sec(0.7)

	# Second run burst so footage lands cleanly in the 65-75 s sweet spot!
	var step_idx := 0
	while float(_frames_recorded) / _fps < 66.0 and step_idx < 26:
		var wait_t := 0.55 if step_idx % 2 == 0 else 1.15
		await _jump_to(_main.game._next_roof().landing_center, wait_t, Vector2.ZERO, step_idx % 3 == 1)
		step_idx += 1
	await _wait_sec(1.5)


# ---------------------------------------------------------------------------
# 2. ESCAPE RUSH (~70 s): visibly faster escalation across ~20+ roofs,
#    stage-2 imminent cracks & tight rhythm, natural collapse + instant retry!
# ---------------------------------------------------------------------------
func _record_escape_rush() -> void:
	Collection.set_escape_mode(EscapeRules.ROUTE_RUSH)
	_main.menu.refresh()
	await _wait_sec(1.0)

	_main.menu.visible = false
	_main._route_id = EscapeRules.ROUTE_RUSH
	_main.hud.visible = true
	_main.hud.endless = true
	_main.hud.reset()
	_main.game.visible = true
	_main.game.start_run(EscapeRules.ROUTE_RUSH, 9001)
	_main.hud.set_best(_main.game._best_at_start)
	_main.hud.set_escape_state(_main.game.escape_snapshot())
	_main.backdrop.set_city(_main.game.city_id)
	_main._sync_city_horizon()
	_main._sync_journey_atmosphere()

	await _wait_sec(1.4)

	# Push deep into Rush (Roofs 1..20) so escalation from 3.20s down to ~1.85s
	# plus narrow widths & lively elevations is unmistakably visible!
	for i in 20:
		var urgency_wait := 0.45
		if i == 3 or i == 8:
			urgency_wait = 1.05 # let cracks build visibly
		elif i == 14:
			# Let cracks hit imminent stage 2 (~76% urgency) right before escaping!
			var dl := _main.game.escape_deadline
			var target_wait := maxf(0.25, dl * 0.62)
			await _wait_sec(target_wait)
			await _save_still("04_escape_rush_imminent")
			await _jump_to(_main.game._next_roof().landing_center, 0.0, Vector2.ZERO, false)
			continue
		elif i >= 15:
			urgency_wait = 0.24 # brisk late-run Rush cadence!
		var off := Vector2.ZERO if (i % 3 != 1) else Vector2(0.15, 0.0)
		await _jump_to(_main.game._next_roof().landing_center, urgency_wait, off, i in [5, 11, 17])

	# On Roof 21, let the fast Rush collapse catch up -> natural roof_collapsed!
	var safety := 0
	while _main.game.is_running() and _main.game.state != Game.State.FALLING and safety < 150:
		await get_tree().process_frame
		safety += 1
	print("RECORD_EVENT rush_collapse roof=%d reason=%s dl=%.2f" % [_main.game.index, _main.game._failure_reason, _main.game.escape_deadline])
	await _wait_game_over()
	await _wait_sec(1.4)

	# Instant zero-fade Play Again restart right into another Rush sprint!
	_main._on_result_action("play_again")
	await _wait_sec(0.8)
	var extra := 0
	while float(_frames_recorded) / _fps < 66.0 and extra < 34:
		var wait_t := 0.55 if extra < 6 else 0.30
		await _jump_to(_main.game._next_roof().landing_center, wait_t, Vector2.ZERO, extra % 3 == 2)
		extra += 1
	await _wait_sec(1.4)


# ---------------------------------------------------------------------------
# 3. FIVE SARAJEVO ROOFTOP PUZZLES — each recorded as a complete playthrough
#    including observation, intentional failure + instant free retry, & win!
# ---------------------------------------------------------------------------
func _start_puzzle(level_id: String) -> void:
	_main.menu.visible = false
	_main._start_v2(level_id, true)
	await _wait_sec(1.1)


func _record_puzzle_01() -> void:
	# Level 1 — First Crossing: varied short/long jumps, fading guide, 1 miss + instant retry -> 3 stars!
	await _start_puzzle("v2_sarajevo_01")
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Demonstrate genuine failure (too-short tap) -> clear coaching -> instant free retry!
	await _short_miss(0.45)
	await _wait_v2_result()
	await _wait_sec(1.3)
	_main._on_v2_result_action("primary")
	await _wait_sec(0.7)
	# Complete all 5 jumps cleanly with Perfects!
	for i in _main.game.v2_level.jump_count():
		await _jump_to(_main.game._next_roof().landing_center, 0.45 if i < 2 else 0.55)
	await _wait_v2_result()
	await _wait_sec(2.0)


func _record_puzzle_02() -> void:
	# Level 2 — The Hidden Charm: converging Safe vs Hidden Charm fork + 2nd off-center charm!
	await _start_puzzle("v2_sarajevo_02")
	# Step 1: Jump to fork launchpad.
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Observe the two converging routes -> switch to Hidden Charm route!
	await _wait_sec(0.85)
	_main.game.set_v2_branch(true)
	await _wait_sec(0.75)
	await _save_still("05_puzzle_02_hidden_charm")
	# Take the narrow elevated Hidden Charm roof!
	await _jump_to(_main.game._next_roof().landing_center, 0.25)
	# Convergence courtyard + chimney roof.
	await _jump_to(_main.game._next_roof().landing_center, 0.50)
	await _jump_to(_main.game._next_roof().landing_center, 0.50)
	# Aim boldly off-center for the 2nd Copper Charm on Step 5!
	var c2_pos := _main.game._next_roof().landing_center + Vector2(1.00, 0.0)
	await _jump_to(c2_pos, 0.65)
	# Safe finale!
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	await _wait_v2_result()
	await _wait_sec(2.0)


func _record_puzzle_03() -> void:
	# Level 3 — Above the Mahala: uneven hillside heights, fail once -> instant retry -> High Terrace + Roof Flow!
	await _start_puzzle("v2_sarajevo_03")
	await _jump_to(_main.game._next_roof().landing_center, 0.40)
	# Intentional overshoot miss on uphill climb -> instant free retry!
	_main.game.input.last_press_pos = Vector2.INF
	_main.game.input.pressed.emit()
	await _wait_sec(1.05)
	_main.game.input.released.emit()
	await _wait_v2_result()
	await _wait_sec(1.2)
	_main._on_v2_result_action("primary")
	await _wait_sec(0.65)
	# Complete the full uphill sequence, choosing High Tower Terrace at Step 3!
	for i in _main.game.v2_level.jump_count():
		if _main.game.index == 2:
			await _wait_sec(0.70)
			_main.game.set_v2_branch(true)
			await _wait_sec(0.60)
			await _save_still("06_puzzle_03_elevation")
		await _jump_to(_main.game._next_roof().landing_center, 0.40)
	await _wait_v2_result()
	await _wait_sec(2.0)


func _record_puzzle_04() -> void:
	# Level 4 — The Missing Pieces: 3 scattered charms across 2 forks + 1 leading-edge precision jump!
	await _start_puzzle("v2_sarajevo_04")
	# Step 1: Launchpad before Fork 1.
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Fork 1: deliberately switch from Direct Roof to Side Tower for Missing Piece #1!
	await _wait_sec(0.75)
	_main.game.set_v2_branch(true)
	await _wait_sec(0.60)
	await _save_still("07_puzzle_04_missing_pieces")
	await _jump_to(_main.game._next_roof().landing_center, 0.25)
	# Step 3: Convergence courtyard.
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Step 4: Deliberate shorter hold to snag Missing Piece #2 tucked near leading edge!
	var piece2 := _main.game._next_roof().landing_center + Vector2(-0.75, 0.0)
	await _jump_to(piece2, 0.65)
	# Fork 2: switch to High Overlook for Missing Piece #3!
	await _wait_sec(0.75)
	_main.game.set_v2_branch(true)
	await _wait_sec(0.55)
	await _jump_to(_main.game._next_roof().landing_center, 0.25)
	# Convergence + Destination!
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	await _wait_v2_result()
	await _wait_sec(2.0)


func _record_puzzle_05() -> void:
	# Level 5 — Light of Baščaršija: night bazaar lantern routing puzzle (5/5 lanterns) -> Sebilj Finale!
	await _start_puzzle("v2_sarajevo_05")
	# Step 1 (Lantern #1) + Step 2 (Fork 1 launchpad).
	await _jump_to(_main.game._next_roof().landing_center, 0.50)
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Fork 1: choose Lantern Balcony for Lantern #2!
	await _wait_sec(0.75)
	_main.game.set_v2_branch(true)
	await _wait_sec(0.55)
	await _jump_to(_main.game._next_roof().landing_center, 0.25)
	# Step 4 (Lantern #3) + Step 5 (Fork 2 launchpad).
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	# Fork 2: choose Coppersmith Roof for Lantern #4!
	await _wait_sec(0.75)
	_main.game.set_v2_branch(true)
	await _wait_sec(0.55)
	await _save_still("08_puzzle_05_bascarsija")
	await _jump_to(_main.game._next_roof().landing_center, 0.25)
	# Step 7 (Lantern #5) + Step 8 (Sebilj Finale!).
	await _jump_to(_main.game._next_roof().landing_center, 0.45)
	await _jump_to(_main.game._next_roof().landing_center, 0.55)
	await _wait_v2_result()
	await _wait_sec(2.2)
