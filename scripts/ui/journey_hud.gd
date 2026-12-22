class_name JourneyHud
extends Control
## Journey strip at the top centre of the HUD: the level name, one pip per
## rooftop (crossed, next, ahead) and two quiet chips for the optional star
## objectives with live progress ("Perfect 2/3", "Score 9/15"). A chip warms
## to amber with a soft chime the moment its target is reached. Everything
## sits on the HUD band, away from the rooftops and the cat.

signal goal_reached(index: int)

var level: JourneyLevel
var _jumps := 0
var _values: Array[int] = [0, 0]
var _met: Array[bool] = [false, false]
var _flash: Array[float] = [0.0, 0.0]
var _pip_pop := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func setup(p_level: JourneyLevel) -> void:
	level = p_level
	_jumps = 0
	_values = [0, 0]
	_met = [false, false]
	_flash = [0.0, 0.0]
	visible = level != null
	queue_redraw()


## Live run numbers. Chips only count progress; stars are still awarded on
## completion by JourneyBook.
func update_run(jumps: int, score: int, perfects: int, best_streak: int) -> void:
	if level == null:
		return
	if jumps != _jumps:
		_pip_pop = 1.0
	_jumps = jumps
	for k in 2:
		var objective := _objective(k)
		if objective == null:
			continue
		var value := score
		match objective.kind:
			JourneyObjective.Kind.PERFECTS_AT_LEAST:
				value = perfects
			JourneyObjective.Kind.PERFECT_STREAK_AT_LEAST:
				value = best_streak
		_values[k] = value
		var met := value >= objective.target
		if met and not _met[k]:
			_flash[k] = 1.0
			goal_reached.emit(k)
		_met[k] = met
	queue_redraw()


func goal_met(k: int) -> bool:
	return k >= 0 and k < 2 and _met[k]


func chip_text(k: int) -> String:
	var objective := _objective(k)
	if objective == null:
		return ""
	var key := "hud.goal.score"
	match objective.kind:
		JourneyObjective.Kind.PERFECTS_AT_LEAST:
			key = "hud.goal.perfects"
		JourneyObjective.Kind.PERFECT_STREAK_AT_LEAST:
			key = "hud.goal.streak"
	return Loc.t(key, [mini(_values[k], objective.target), objective.target])


func _objective(k: int) -> JourneyObjective:
	# Objective 0 is always "complete"; the chips show 1 and 2.
	if level == null or k + 1 >= level.objectives.size():
		return null
	return level.objectives[k + 1]


func _process(delta: float) -> void:
	if not visible:
		return
	var animating := _pip_pop > 0.0 or _flash[0] > 0.0 or _flash[1] > 0.0
	if not animating:
		return
	_t += delta
	_pip_pop = maxf(0.0, _pip_pop - delta * 3.0)
	for k in 2:
		_flash[k] = maxf(0.0, _flash[k] - delta * 0.9)
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var cx := size.x * 0.5
	# Level name.
	var font := Typo.display(600.0, 40.0, 50.0, 0.0)
	var fs := 25
	var title := level.title()
	draw_string_outline(font, Vector2(0, 24), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 6, Pal.with_alpha(Pal.DEEP_NAVY, 0.55))
	draw_string(font, Vector2(0, 24), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Pal.CREAM)
	# Rooftop pips.
	var total := level.jump_count()
	var gap := clampf(200.0 / float(maxi(total, 1)), 11.0, 18.0)
	var x0 := cx - gap * float(total - 1) * 0.5
	var y := 44.0
	for i in total:
		var p := Vector2(x0 + gap * float(i), y)
		if i < _jumps:
			var grow := 1.0 + (0.5 * _pip_pop if i == _jumps - 1 else 0.0)
			draw_circle(p, 4.2 * grow, Pal.AMBER)
		elif i == _jumps:
			draw_arc(p, 4.6, 0.0, TAU, 16, Pal.with_alpha(Pal.CREAM, 0.9), 1.8, true)
		else:
			draw_circle(p, 2.6, Pal.with_alpha(Pal.CREAM, 0.42))
	# Goal chips.
	var chips: Array[int] = []
	for k in 2:
		if _objective(k) != null:
			chips.append(k)
	if chips.is_empty():
		return
	var cfont := Typo.ui_semibold()
	var cfs := 18
	var widths: Array[float] = []
	var sum := 0.0
	for k in chips:
		var w := cfont.get_string_size(chip_text(k), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x + 50.0
		widths.append(w)
		sum += w
	sum += 10.0 * float(chips.size() - 1)
	var x := cx - sum * 0.5
	for n in chips.size():
		var k := chips[n]
		var r := Rect2(x, 60.0, widths[n], 34.0)
		var met := _met[k]
		var f := _flash[k]
		if f > 0.0:
			UiDraw.round_rect(self, r.grow(6.0 * f), 20, Pal.with_alpha(Pal.AMBER, 0.25 * f))
		UiDraw.round_rect(self, r, 17, Pal.with_alpha(Pal.DEEP_NAVY, 0.58), Pal.with_alpha(Pal.AMBER if met else Pal.CREAM, 0.6 if met else 0.2), 2)
		var sc := r.position + Vector2(20.0, 17.0)
		if met:
			UiDraw.star(self, sc, 9.5 * (1.0 + 0.35 * f), Pal.AMBER)
		else:
			var pts := PackedVector2Array()
			for j in 11:
				var ang := TAU * float(j) / 10.0 - PI * 0.5
				pts.append(sc + Vector2(cos(ang), sin(ang)) * (9.0 if j % 2 == 0 else 4.1))
			draw_polyline(pts, Pal.with_alpha(Pal.CREAM, 0.7), 1.5, true)
		draw_string(cfont, Vector2(r.position.x + 36.0, r.position.y + 24.0), chip_text(k), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Pal.AMBER if met else Pal.with_alpha(Pal.CREAM, 0.92))
		x += widths[n] + 10.0
