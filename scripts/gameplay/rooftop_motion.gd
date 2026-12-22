class_name RooftopMotion
extends Node2D
## Lightweight ambient animation drawn on top of a rooftop: chimney smoke puffs
## and gently twinkling string lights. Purely decorative, never affects gameplay.

var roof: Rooftop
var _t: float = 0.0
var _puffs: Array = []
var _bulbs: Array = []


func setup(p_roof: Rooftop) -> void:
	roof = p_roof
	z_index = 2
	if roof.def.has_smoke:
		for i in 5:
			_puffs.append({"phase": float(i) / 5.0, "sway": 0.6 + 0.4 * float((i * 37) % 10) / 10.0, "grow": 0.8 + 0.25 * float((i * 53) % 10) / 10.0})
	if roof.def.style == RooftopDef.Style.GARDEN:
		_bulbs = roof.garden_bulb_points()


func _process(delta: float) -> void:
	if roof == null or roof.def == null or not is_visible_in_tree():
		return
	_t += delta
	var vp := get_viewport_rect()
	var screen_pos := get_global_transform_with_canvas().origin
	if screen_pos.x < -360.0 or screen_pos.x > vp.size.x + 360.0 or screen_pos.y < -420.0 or screen_pos.y > vp.size.y + 420.0:
		return
	queue_redraw()


func _draw() -> void:
	if roof == null or roof.def == null:
		return
	if not _puffs.is_empty():
		_draw_smoke()
	if not _bulbs.is_empty() and roof.def.city_detail != "paris":
		_draw_twinkle()


func _draw_smoke() -> void:
	var origin := roof.smoke_origin()
	for puff in _puffs:
		var p: float = fposmod(_t * 0.15 + puff["phase"], 1.0)
		var sway: float = puff["sway"]
		var grow: float = puff["grow"]
		var pos := origin + Vector2(sin(p * 5.2 + sway * 5.0) * (6.0 + p * 20.0) * sway + p * 26.0, -p * 105.0)
		var r := lerpf(5.5, 21.0, p) * grow
		var life: float = sin(p * PI)
		var alpha := 0.26 * pow(life, 1.1)
		var col := Pal.mix(Pal.mix(Pal.CREAM, Pal.LAVENDER, 0.35), Pal.LAVENDER, p * 0.75)
		draw_circle(pos, r, Pal.with_alpha(col, alpha))
		draw_circle(pos + Vector2(-r * 0.25, -r * 0.25), r * 0.62, Pal.with_alpha(Pal.CREAM, alpha * 0.55))


func _draw_twinkle() -> void:
	for i in _bulbs.size():
		var p: Vector2 = _bulbs[i] + Vector2(0, 5)
		var pulse: float = 0.5 + 0.5 * sin(_t * 2.1 + float(i) * 1.37)
		var glow := 8.0 + 5.0 * pulse
		draw_circle(p, glow, Pal.with_alpha(Pal.AMBER, 0.07 + 0.07 * pulse))
