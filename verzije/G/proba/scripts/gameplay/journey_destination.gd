class_name JourneyDestination
extends Node2D
## The goal on a Journey level's last rooftop, standing at the back of the
## landing area so the cat always lands in front of it. A warm lantern on
## ordinary levels; on the chapter finale a sealed letter under a string of
## lights, which lifts away when the cat arrives. Decorative only: it is not
## part of the rooftop geometry and never touches landing or camera code.

var kind: int = JourneyAtmosphere.Destination.LANTERN
var _t := 0.0
var _arrived := -1.0
var _span := Vector2(40, 0)


## [param back] is the screen position of the landing area's back corner,
## [param span] the screen vector across the back edge (for the light string).
func setup(p_kind: int, span: Vector2) -> void:
	kind = p_kind
	_span = span
	queue_redraw()


func arrive() -> void:
	_arrived = 0.0


func arrived() -> bool:
	return _arrived >= 0.0


func _process(delta: float) -> void:
	_t += delta
	if _arrived >= 0.0:
		_arrived += delta
	queue_redraw()


func _draw() -> void:
	match kind:
		JourneyAtmosphere.Destination.LETTER:
			_draw_letter()
		_:
			_draw_lantern(Vector2.ZERO, 1.0)


func _draw_lantern(at: Vector2, k: float) -> void:
	var lit := 1.0 + (minf(_arrived, 0.6) / 0.6 * 0.6 if _arrived >= 0.0 else 0.0)
	var flicker := 0.85 + 0.15 * sin(_t * 5.3) * sin(_t * 2.1)
	var post := Color("2a2533")
	draw_line(at, at + Vector2(0, -44) * k, post, 3.0 * k, true)
	draw_line(at + Vector2(0, -44) * k, at + Vector2(9, -44) * k, post, 2.0 * k, true)
	var c := at + Vector2(9, -34) * k
	for i in 4:
		draw_circle(c, (34.0 - i * 7.0) * k * lit, Color(1.0, 0.78, 0.42, 0.045 * flicker * lit))
	draw_rect(Rect2(c - Vector2(5, 7) * k, Vector2(10, 14) * k), Color(1.0, 0.86, 0.56, 0.95 * flicker))
	draw_rect(Rect2(c - Vector2(5, 7) * k, Vector2(10, 14) * k), post, false, 1.5 * k)
	draw_line(c + Vector2(-6, -8) * k, c + Vector2(6, -8) * k, post, 2.0 * k, true)


func _draw_letter() -> void:
	# A sagging string of bulbs across the back of the roof.
	var a := -_span * 0.5 + Vector2(0, -38)
	var b := _span * 0.5 + Vector2(0, -38)
	var post := Color("2a2533")
	draw_line(-_span * 0.5, a, post, 2.5, true)
	draw_line(_span * 0.5, b, post, 2.5, true)
	var prev := a
	for i in range(1, 13):
		var t := float(i) / 12.0
		var p := a.lerp(b, t) + Vector2(0, sin(t * PI) * 14.0)
		draw_line(prev, p, Color(0.1, 0.1, 0.16, 0.7), 1.2, true)
		prev = p
		if i < 12:
			var f := 0.75 + 0.25 * sin(_t * 2.4 + float(i) * 1.3)
			draw_circle(p + Vector2(0, 3), 7.0, Color(1.0, 0.8, 0.45, 0.12 * f))
			draw_circle(p + Vector2(0, 3), 2.4, Color(1.0, 0.9, 0.62, f))
	# The letter: rests on a little crate, then lifts and fades on arrival.
	var crate := Color("6b4a3a")
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -4), Vector2(14, -4), Vector2(14, 6), Vector2(-14, 6)]), crate)
	draw_line(Vector2(-14, -4), Vector2(14, -4), crate.lightened(0.2), 1.5, true)
	var lift := 0.0
	var alpha := 1.0
	if _arrived >= 0.0:
		lift = ease(minf(_arrived / 1.4, 1.0), 0.4) * 90.0
		alpha = clampf(1.6 - _arrived / 1.1, 0.0, 1.0)
	var bob := sin(_t * 2.0) * 2.0
	var c := Vector2(0, -18 - lift + bob)
	var glow := 0.6 + 0.4 * sin(_t * 2.6)
	for i in 3:
		draw_circle(c, (30.0 - i * 8.0), Color(1.0, 0.82, 0.5, 0.06 * glow * alpha))
	var env := Rect2(c - Vector2(15, 10), Vector2(30, 20))
	draw_rect(env, Color(Pal.CREAM, alpha))
	draw_polyline(PackedVector2Array([env.position, c + Vector2(0, 2), Vector2(env.end.x, env.position.y)]), Color(Pal.STONE_DARK, alpha), 1.4, true)
	draw_circle(c + Vector2(0, 2), 3.6, Color(Pal.TERRACOTTA, alpha))
	if _arrived >= 0.0 and _arrived < 1.6:
		for i in 6:
			var ang := float(i) / 6.0 * TAU + _arrived * 2.0
			var r := 16.0 + _arrived * 40.0
			draw_circle(c + Vector2(cos(ang), sin(ang)) * r, 2.0, Color(Pal.AMBER, clampf(1.0 - _arrived / 1.6, 0.0, 1.0)))
