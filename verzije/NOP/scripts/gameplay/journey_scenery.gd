class_name JourneyScenery
extends Node2D
## Journey landmarks on the horizon band; parent is the Backdrop, drawn after
## the city skyline so they stand in front of it and behind the street haze
## and every rooftop. Purely decorative and fully procedural: two Ottoman
## minarets with a domed prayer hall for "Between the Minarets", and the
## Sebilj fountain kiosk under a string of lanterns for the chapter finale.

var landmark: int = JourneyAtmosphere.Landmark.NONE:
	set(v):
		landmark = v
		visible = v != JourneyAtmosphere.Landmark.NONE
		set_process(visible)
		queue_redraw()
var tint := Color(1, 1, 1, 1)
var _t := 0.0


func _ready() -> void:
	visible = landmark != JourneyAtmosphere.Landmark.NONE
	set_process(visible)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _area() -> Vector2:
	var p := get_parent()
	return (p as Control).size if p is Control else get_viewport_rect().size


func _pan() -> Vector2:
	var p := get_parent()
	return p.get("_pan") if p != null and "_pan" in p else Vector2.ZERO


func _draw() -> void:
	var s := _area()
	if s.x < 8.0 or s.y < 8.0:
		return
	var base := s.y * Backdrop.DECOR_HORIZON + s.y * 0.012
	var unit := clampf(s.x / 720.0, 0.62, 1.55)
	var ink := Color("2b2c48") * Color(tint.r, tint.g, tint.b, 1.0)
	var light := Pal.with_alpha(Pal.AMBER, 0.75)
	match landmark:
		JourneyAtmosphere.Landmark.MINARETS:
			var pan := _pan().x * 26.0
			_mosque(Vector2(s.x * 0.5 - pan, base), unit * 1.05, ink, light)
			_minaret(Vector2(s.x * 0.17 - pan * 1.2, base), unit * 1.25, ink, light)
			_minaret(Vector2(s.x * 0.83 - pan * 1.2, base), unit * 1.12, ink, light)
		JourneyAtmosphere.Landmark.SEBILJ:
			var pan := _pan().x * 22.0
			_lantern_string(s, base, unit, pan)
			_sebilj(Vector2(s.x * 0.3 - pan, base), unit * 1.15, ink, light)
			_minaret(Vector2(s.x * 0.78 - pan * 0.8, base), unit * 0.95, ink, light)


## A slender Ottoman minaret: square base, tall shaft, a šerefe balcony with
## a lit rim, the upper shaft and a pointed lead cap with its finial.
func _minaret(at: Vector2, u: float, ink: Color, light: Color) -> void:
	var shaft := 5.5 * u
	draw_rect(Rect2(at.x - 8.0 * u, at.y - 26.0 * u, 16.0 * u, 26.0 * u), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -26) * u, at + Vector2(8, -26) * u, at + Vector2(shaft / u, -34) * u, at + Vector2(-shaft / u, -34) * u]), ink)
	draw_rect(Rect2(at.x - shaft, at.y - 150.0 * u, shaft * 2.0, 118.0 * u), ink)
	# Šerefe balcony.
	var b := at + Vector2(0, -150) * u
	draw_colored_polygon(PackedVector2Array([b + Vector2(-11, 0) * u, b + Vector2(11, 0) * u, b + Vector2(shaft / u, 7) * u, b + Vector2(-shaft / u, 7) * u]), ink)
	draw_rect(Rect2(b.x - 11.0 * u, b.y - 4.0 * u, 22.0 * u, 4.0 * u), ink)
	var glow := 0.55 + 0.25 * sin(_t * 1.3 + at.x)
	draw_line(b + Vector2(-10, -2) * u, b + Vector2(10, -2) * u, Pal.with_alpha(light, light.a * glow), 1.6 * u, true)
	draw_rect(Rect2(b.x - 4.6 * u, b.y - 34.0 * u, 9.2 * u, 30.0 * u), ink)
	# Lead cap and alem.
	draw_colored_polygon(PackedVector2Array([b + Vector2(-5.6, -34) * u, b + Vector2(5.6, -34) * u, b + Vector2(0, -66) * u]), ink)
	draw_line(b + Vector2(0, -66) * u, b + Vector2(0, -75) * u, ink, 1.6 * u, true)
	draw_circle(b + Vector2(0, -71) * u, 1.6 * u, ink)


## Domed prayer hall with a portico and three lit arches.
func _mosque(at: Vector2, u: float, ink: Color, light: Color) -> void:
	draw_rect(Rect2(at.x - 62.0 * u, at.y - 34.0 * u, 124.0 * u, 34.0 * u), ink)
	draw_circle(at + Vector2(0, -34) * u, 38.0 * u, ink)
	draw_line(at + Vector2(0, -72) * u, at + Vector2(0, -86) * u, ink, 2.0 * u, true)
	for k: float in [-46.0, 46.0]:
		draw_circle(at + Vector2(k, -34) * u, 14.0 * u, ink)
	for k: float in [-24.0, 0.0, 24.0]:
		var x: float = at.x + k * u
		var r := Rect2(x - 4.5 * u, at.y - 20.0 * u, 9.0 * u, 14.0 * u)
		draw_rect(r, Pal.with_alpha(light, 0.5))
		draw_circle(Vector2(r.get_center().x, r.position.y), 4.5 * u, Pal.with_alpha(light, 0.5))


## Sebilj: the octagonal wooden fountain kiosk with its broad green-copper
## dome, as seen at dusk from the square.
func _sebilj(at: Vector2, u: float, ink: Color, light: Color) -> void:
	draw_rect(Rect2(at.x - 30.0 * u, at.y - 4.0 * u, 60.0 * u, 4.0 * u), ink)
	draw_rect(Rect2(at.x - 22.0 * u, at.y - 40.0 * u, 44.0 * u, 36.0 * u), ink)
	for k: float in [-13.0, 0.0, 13.0]:
		var r := Rect2(at.x + (k - 4.0) * u, at.y - 34.0 * u, 8.0 * u, 22.0 * u)
		draw_rect(r, Pal.with_alpha(light, 0.62))
		draw_circle(Vector2(r.get_center().x, r.position.y), 4.0 * u, Pal.with_alpha(light, 0.62))
	# Wide eave and dome.
	draw_colored_polygon(PackedVector2Array([at + Vector2(-34, -40) * u, at + Vector2(34, -40) * u, at + Vector2(26, -47) * u, at + Vector2(-26, -47) * u]), ink)
	var dome := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		dome.append(at + Vector2(cos(a) * 26.0, -47.0 + sin(a) * 24.0) * u)
	draw_colored_polygon(dome, ink)
	draw_line(at + Vector2(0, -71) * u, at + Vector2(0, -83) * u, ink, 2.0 * u, true)
	draw_circle(at + Vector2(0, -77) * u, 2.0 * u, ink)


## A sagging string of warm lanterns across the horizon (Baščaršija evening).
func _lantern_string(s: Vector2, base: float, u: float, pan: float) -> void:
	var y0 := base - s.y * 0.085
	var a := Vector2(-20.0 - pan, y0)
	var b := Vector2(s.x + 20.0 - pan, y0 - s.y * 0.012)
	var steps := 22
	var wire := Color(0.12, 0.12, 0.2, 0.55)
	var prev := a
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var p := a.lerp(b, t) + Vector2(0.0, sin(t * PI) * 34.0 * u)
		draw_line(prev, p, wire, 1.2, true)
		prev = p
		if i % 2 == 0 and i < steps:
			var flicker := 0.75 + 0.25 * sin(_t * 2.1 + float(i) * 1.7)
			draw_circle(p + Vector2(0, 5.0 * u), 9.0 * u, Pal.with_alpha(Pal.AMBER, 0.08 * flicker))
			draw_circle(p + Vector2(0, 5.0 * u), 3.2 * u, Pal.with_alpha(Pal.mix(Pal.AMBER, Pal.CREAM, 0.4), 0.9 * flicker))
