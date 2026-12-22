class_name E2EProbe
extends Node
## Read-only game state for the Web end-to-end test (tools/webtest).
##
## Exists only in a Web build opened with ?e2e=1 in the URL; players never
## get it. Once per frame it writes a JSON snapshot of the game state to
## window.krovoviE2E so the test can wait on real state (screen, game state,
## charge, landings, run end) instead of guessing from pixels and fixed
## sleeps. It reads only: no input, no state change, nothing stored or sent
## anywhere. Input still goes through the browser (touch, mouse, keyboard).

var main: Main
## Seconds of process time since the probe started (the test's clock for
## timeouts: they follow game time, not the host's frame rate).
var _time := 0.0
var _runs_ended := 0
var _last_end := ""
var _frame_us := -1
var _frame_ms := 0.0
var _prev_hold := 0.0
var _window_key := ""
var _window := Vector2(-1.0, -1.0)


static func attach(p_main: Main) -> void:
	if not OS.has_feature("web"):
		return
	if not bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).has('e2e')", true)):
		return
	var probe := E2EProbe.new()
	probe.name = "E2EProbe"
	probe.main = p_main
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	probe.process_priority = 1000
	p_main.add_child(probe)


func _ready() -> void:
	main.game.run_ended.connect(_on_run_ended)


func _on_run_ended(kind: String, _summary: Dictionary) -> void:
	_runs_ended += 1
	_last_end = kind


func _screen() -> String:
	if main.game_over.is_open():
		return "game_over"
	if main.completion.is_open():
		return "complete"
	if main.pause_menu.is_open():
		return "paused"
	if main.game.is_running():
		return "gameplay"
	if main.menu.visible:
		return "menu"
	return "other"


## Charge ratios [lo, hi] whose hold lands the next jump (Perfect or Normal),
## found by trying holds 2 ms apart through the game's own launch geometry
## (as Game._launch_jump) and landing rule (LandingEvaluator, as
## Game._resolve_landing). Vector2(-1, -1) when no hold lands. When several
## ranges land, the widest one. tests/e2e_probe_check.gd plays holds at and
## just past both ends through the real Game to keep this honest.
static func success_window(g: Game) -> Vector2:
	var next: RooftopGeometry = g._next_roof()
	if next == null:
		return Vector2(-1.0, -1.0)
	var from := g.current_ground
	var dir := Vector2.RIGHT
	var to_next := next.landing_center - from
	if to_next.length() > 0.0001:
		dir = to_next.normalized()
	var relief := g.landing_relief()
	var steps := int(ceil(g.tuning.max_charge_time / 0.002))
	var best := Vector2(-1.0, -1.0)
	var start := -1.0
	var last_ok := -1.0
	for i in steps + 1:
		var held := g.tuning.max_charge_time * float(i) / float(steps)
		var point := JumpCalculator.landing_point(from, dir, g.tuning.distance_for_charge(held))
		var ok := LandingEvaluator.evaluate(point, next, g.tuning, dir, relief).is_success()
		var ratio := g.tuning.charge_ratio(held)
		if ok:
			if start < 0.0:
				start = ratio
			last_ok = ratio
		if (not ok or i == steps) and start >= 0.0:
			if best.x < 0.0 or last_ok - start > best.y - best.x:
				best = Vector2(start, last_ok)
			start = -1.0
	return best


## Normalized centre (0..1 of the viewport) of a visible button, or [] when the
## button is not on screen. The browser test multiplies it by the canvas rect.
func _ui_target(control: Control) -> Array:
	if control == null or not control.is_visible_in_tree() or control.size.x < 1.0:
		return []
	var vp := control.get_viewport().get_visible_rect().size
	if vp.x < 1.0 or vp.y < 1.0:
		return []
	var c := control.get_global_rect().get_center()
	return [snappedf(c.x / vp.x, 0.0001), snappedf(c.y / vp.y, 0.0001)]


## Navigation buttons the browser test taps to reach Classic: the menu's
## Journey button and, on the chapter screen, the Classic route button.
func _ui_targets() -> Dictionary:
	var out := {}
	if main.menu.visible and main.menu._play_btn != null:
		var journey := _ui_target(main.menu._play_btn)
		if not journey.is_empty():
			out["journey"] = journey
	if main.journey_screen.is_open() and main.journey_screen._classic_btn != null:
		var classic := _ui_target(main.journey_screen._classic_btn)
		if not classic.is_empty():
			out["classic"] = classic
	return out


func _current_window(g: Game) -> Vector2:
	if not g.is_running() or not (g.state == Game.State.IDLE or g.state == Game.State.CHARGING):
		return Vector2(-1.0, -1.0)
	var next: RooftopGeometry = g._next_roof()
	if next == null:
		return Vector2(-1.0, -1.0)
	var key := "%s|%d|%s|%s|%s" % [g.route_id, g.index, g.current_ground, next.landing_center, next.landing_rect]
	if key != _window_key:
		_window_key = key
		_window = success_window(g)
	return _window


func snapshot(delta: float) -> Dictionary:
	var g := main.game
	var win := _current_window(g)
	var target := -1.0
	if g.is_running() and (g.state == Game.State.IDLE or g.state == Game.State.CHARGING):
		var need := g.tuning.charge_time_for_distance(g._next_center_distance())
		target = clampf(need / g.tuning.max_charge_time, 0.0, 1.0)
	return {
		"frame": Engine.get_process_frames(),
		"game_time": snappedf(_time, 0.001),
		"dt": snappedf(delta, 0.0001),
		"fps": Engine.get_frames_per_second(),
		"screen": _screen(),
		"running": g.is_running(),
		"state": Game.State.keys()[g.state],
		"route": g.route_id,
		"city": g.city_id,
		"jumps": g.index,
		"score": g.score.score,
		"perfects": g.score.perfects,
		"launches": g.launches,
		"landings": g.landings,
		"last_landing": g.last_landing,
		"failure": g._failure_reason,
		"charge": snappedf(g.charge_ratio(), 0.0001),
		"hold": snappedf(g._hold, 0.0001),
		"step": snappedf(maxf(g._hold - _prev_hold, 0.0) / g.tuning.max_charge_time, 0.0001) if g.state == Game.State.CHARGING else 0.0,
		"target": snappedf(target, 0.0001),
		"window": [snappedf(win.x, 0.0001), snappedf(win.y, 0.0001)],
		"frame_ms": snappedf(_frame_ms, 0.1),
		"launch_hold": snappedf(g.last_launch_hold, 0.0001),
		"stall_added": snappedf(g.charge_timer.stall_added, 0.0001),
		"max_charge": g.tuning.max_charge_time,
		"input": g.input.held_kind(),
		"runs_ended": _runs_ended,
		"last_end": _last_end,
		"ui": _ui_targets(),
	}


func _process(delta: float) -> void:
	_time += delta
	# Wall time between frames: unlike delta, it is not capped at 133 ms, so
	# the test can tell how coarse the host's frames really are.
	var now := Time.get_ticks_usec()
	_frame_ms = (now - _frame_us) / 1000.0 if _frame_us >= 0 else 0.0
	_frame_us = now
	JavaScriptBridge.eval("window.krovoviE2E=%s;" % JSON.stringify(snapshot(delta)), true)
	var g := main.game
	_prev_hold = g._hold if g.state == Game.State.CHARGING else 0.0
