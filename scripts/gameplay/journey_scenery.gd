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
		JourneyAtmosphere.Landmark.HAGIA:
			var pan := _pan().x * 24.0
			_minaret(Vector2(s.x * 0.11 - pan * 1.25, base), unit * 1.2, ink, light)
			_minaret(Vector2(s.x * 0.89 - pan * 1.25, base), unit * 1.2, ink, light)
			_hagia(Vector2(s.x * 0.5 - pan, base), unit * 1.06, ink, light)
		JourneyAtmosphere.Landmark.GALATA:
			var pan := _pan().x * 26.0
			_low_roofs(Vector2(s.x * 0.2 - pan * 0.7, base), unit * 0.95, ink, light)
			_cypress(Vector2(s.x * 0.88 - pan * 0.9, base), unit * 1.0, ink)
			_galata(Vector2(s.x * 0.72 - pan, base), unit * 1.12, ink, light)
		JourneyAtmosphere.Landmark.EIFFEL:
			var pan := _pan().x * 28.0
			_low_roofs(Vector2(s.x * 0.22 - pan * 0.6, base), unit * 0.9, ink, light)
			_eiffel(Vector2(s.x * 0.74 - pan, base), unit * 1.08, ink, light)
		JourneyAtmosphere.Landmark.SACRE_COEUR:
			var pan := _pan().x * 24.0
			_hill(s, base, unit, pan, ink)
			_low_roofs(Vector2(s.x * 0.18 - pan * 0.6, base), unit * 0.85, ink, light)
			_sacre_coeur(Vector2(s.x * 0.68 - pan, base), unit * 1.05, ink, light)
		JourneyAtmosphere.Landmark.NOTRE_DAME:
			var pan := _pan().x * 24.0
			_low_roofs(Vector2(s.x * 0.12 - pan * 0.5, base), unit * 0.8, ink, light)
			_low_roofs(Vector2(s.x * 0.88 - pan * 0.5, base), unit * 0.8, ink, light)
			_notre_dame(Vector2(s.x * 0.5 - pan, base), unit * 1.06, ink, light)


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


func _shape(at: Vector2, u: float, ink: Color, pts: Array) -> void:
	var poly := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		poly.append(at + Vector2(pts[i], pts[i + 1]) * u)
	draw_colored_polygon(poly, ink)


func _lit_window(at: Vector2, u: float, light: Color, alpha: float) -> void:
	var c := Pal.with_alpha(light, clampf(alpha, 0.0, 1.0))
	var r := Rect2(at.x - 4.0 * u, at.y - 18.0 * u, 8.0 * u, 18.0 * u)
	draw_rect(r, c)
	draw_circle(Vector2(at.x, r.position.y), 4.0 * u, c)


## A few small pitched houses along the horizon, shared by the city landmarks.
func _low_roofs(at: Vector2, u: float, ink: Color, light: Color) -> void:
	for k in 3:
		var x: float = at.x + (float(k) - 1.0) * 46.0 * u
		var w := (18.0 + 4.0 * float((k * 5) % 3)) * u
		var h := (22.0 + 5.0 * float((k * 7) % 3)) * u
		draw_rect(Rect2(x - w, at.y - h, w * 2.0, h), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w - 4.0 * u, at.y - h), Vector2(x, at.y - h - 16.0 * u), Vector2(x + w + 4.0 * u, at.y - h)]), ink)
		_lit_window(Vector2(x - w * 0.35, at.y - 4.0 * u), u * 0.8, light, 0.42)
		if k % 2 == 0:
			_lit_window(Vector2(x + w * 0.3, at.y - 4.0 * u), u * 0.8, light, 0.34)
		draw_rect(Rect2(x + w * 0.45, at.y - h - 16.0 * u, 5.0 * u, 16.0 * u), ink)


func _cypress(at: Vector2, u: float, ink: Color) -> void:
	draw_rect(Rect2(at.x - 2.0 * u, at.y - 16.0 * u, 4.0 * u, 16.0 * u), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -14) * u, at + Vector2(0, -74) * u, at + Vector2(11, -14) * u]), ink)


## Montmartre's hill under the basilica: a long soft mound on the horizon.
func _hill(s: Vector2, base: float, u: float, pan: float, ink: Color) -> void:
	var pts := PackedVector2Array()
	var cx := s.x * 0.68 - pan
	var w := s.x * 0.46
	pts.append(Vector2(cx - w, base + 4.0))
	for i in 21:
		var t := float(i) / 20.0
		var x := cx - w + t * w * 2.0
		pts.append(Vector2(x, base - sin(t * PI) * 44.0 * u))
	pts.append(Vector2(cx + w, base + 4.0))
	draw_colored_polygon(pts, ink)


## Hagia Sophia: a great central dome between half-domes, four minarets and
## a row of warm arched windows.
func _hagia(at: Vector2, u: float, ink: Color, light: Color) -> void:
	draw_rect(Rect2(at.x - 106.0 * u, at.y - 10.0 * u, 212.0 * u, 10.0 * u), ink)
	draw_rect(Rect2(at.x - 94.0 * u, at.y - 40.0 * u, 188.0 * u, 32.0 * u), ink)
	for k: float in [-78.0, 78.0]:
		draw_circle(at + Vector2(k, -38.0) * u, 20.0 * u, ink)
	for k: float in [-46.0, 46.0]:
		draw_circle(at + Vector2(k, -48.0) * u, 28.0 * u, ink)
	draw_rect(Rect2(at.x - 44.0 * u, at.y - 78.0 * u, 88.0 * u, 34.0 * u), ink)
	draw_circle(at + Vector2(0, -78.0) * u, 46.0 * u, ink)
	draw_arc(at + Vector2(0, -78.0) * u, 45.0 * u, PI + 0.28, TAU - 0.28, 24, Pal.with_alpha(light, 0.42), 1.8 * u, true)
	for k: float in [-46.0, 46.0]:
		draw_arc(at + Vector2(k, -48.0) * u, 27.0 * u, PI + 0.4, TAU - 0.4, 16, Pal.with_alpha(light, 0.28), 1.4 * u, true)
	draw_line(at + Vector2(0, -124.0) * u, at + Vector2(0, -140.0) * u, ink, 2.4 * u, true)
	draw_circle(at + Vector2(0, -134.0) * u, 3.0 * u, ink)
	for k in range(-6, 7):
		if absi(k) == 3:
			continue
		_lit_window(at + Vector2(float(k) * 13.5, -14.0) * u, u * 0.92, light, 0.5 + 0.12 * sin(_t * 1.1 + float(k)))
	_minaret(at + Vector2(-116, 0) * u, u * 0.92, ink, light)
	_minaret(at + Vector2(116, 0) * u, u * 0.92, ink, light)
	_minaret(at + Vector2(-62, 8) * u, u * 0.55, ink, light)
	_minaret(at + Vector2(62, 8) * u, u * 0.55, ink, light)


## Galata Tower: a tapered stone drum with a gallery ring and conical lead cap.
func _galata(at: Vector2, u: float, ink: Color, light: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-21, -152) * u, at + Vector2(21, -152) * u, at + Vector2(27, 0) * u, at + Vector2(-27, 0) * u]), ink)
	for y: float in [-126.0, -88.0, -48.0]:
		var hw := 24.0 if y > -100.0 else 23.0
		draw_line(at + Vector2(-hw, y) * u, at + Vector2(hw, y) * u, Pal.with_alpha(ink.lightened(0.2), 0.8), 1.4 * u, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-29, -152) * u, at + Vector2(29, -152) * u, at + Vector2(26, -142) * u, at + Vector2(-26, -142) * u]), ink)
	draw_line(at + Vector2(-27, -146) * u, at + Vector2(27, -146) * u, Pal.with_alpha(light, 0.4 + 0.2 * sin(_t * 1.4)), 1.6 * u, true)
	draw_rect(Rect2(at.x - 19.0 * u, at.y - 174.0 * u, 38.0 * u, 24.0 * u), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-22, -174) * u, at + Vector2(22, -174) * u, at + Vector2(0, -224) * u]), ink)
	draw_line(at + Vector2(0, -224) * u, at + Vector2(0, -238) * u, ink, 2.2 * u, true)
	for tier in 3:
		var y := -30.0 - float(tier) * 40.0
		for k: float in [-10.0, 6.0]:
			_lit_window(at + Vector2(k, y) * u, u * 0.86, light, 0.46 + 0.1 * sin(_t * 1.3 + float(tier) + k))


## The Eiffel Tower: open arch at the foot, three platforms, iron lattice and
## a softly pulsing beacon on top.
func _eiffel(at: Vector2, u: float, ink: Color, light: Color) -> void:
	var glow := 0.5 + 0.2 * sin(_t * 1.2)
	draw_circle(at + Vector2(0, -150.0) * u, 98.0 * u, Pal.with_alpha(Pal.AMBER, 0.045 * glow))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-58, 0) * u, at + Vector2(-28, 0) * u, at + Vector2(-14, -70) * u, at + Vector2(-38, -70) * u]), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(58, 0) * u, at + Vector2(28, 0) * u, at + Vector2(14, -70) * u, at + Vector2(38, -70) * u]), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-38, -70) * u, at + Vector2(38, -70) * u, at + Vector2(22, -140) * u, at + Vector2(-22, -140) * u]), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-22, -140) * u, at + Vector2(22, -140) * u, at + Vector2(11, -205) * u, at + Vector2(-11, -205) * u]), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -205) * u, at + Vector2(11, -205) * u, at + Vector2(5, -258) * u, at + Vector2(-5, -258) * u]), ink)
	draw_line(at + Vector2(0, -258) * u, at + Vector2(0, -282) * u, ink, 2.2 * u, true)
	draw_rect(Rect2(at.x - 46.0 * u, at.y - 74.0 * u, 92.0 * u, 6.0 * u), ink)
	draw_rect(Rect2(at.x - 30.0 * u, at.y - 144.0 * u, 60.0 * u, 5.0 * u), ink)
	draw_rect(Rect2(at.x - 16.0 * u, at.y - 208.0 * u, 32.0 * u, 4.0 * u), ink)
	var grid := Pal.with_alpha(ink.lightened(0.24), 0.7)
	for k in 5:
		var y := -82.0 - float(k) * 14.0
		var hw := 36.0 - float(k) * 5.6
		draw_line(at + Vector2(-hw, y) * u, at + Vector2(hw, y - 10.0) * u, grid, 1.1 * u, true)
		draw_line(at + Vector2(hw, y) * u, at + Vector2(-hw, y - 10.0) * u, grid, 1.1 * u, true)
	var flicker := 0.65 + 0.35 * sin(_t * 2.2)
	draw_line(at + Vector2(-44, -70) * u, at + Vector2(44, -70) * u, Pal.with_alpha(light, 0.5 * flicker), 1.8 * u, true)
	draw_line(at + Vector2(-28, -140) * u, at + Vector2(28, -140) * u, Pal.with_alpha(light, 0.46 * flicker), 1.5 * u, true)
	draw_circle(at + Vector2(0, -264.0) * u, 22.0 * u, Pal.with_alpha(light, 0.07 * flicker))
	draw_circle(at + Vector2(0, -264.0) * u, 3.4 * u, Pal.with_alpha(light, 0.55 + 0.35 * flicker))


## Sacré-Cœur: white domes and a campanile crowning the hill.
func _sacre_coeur(at: Vector2, u: float, ink: Color, light: Color) -> void:
	var y0 := -40.0
	draw_rect(Rect2(at.x - 68.0 * u, at.y + (y0 - 40.0) * u, 136.0 * u, 44.0 * u), ink)
	draw_rect(Rect2(at.x - 30.0 * u, at.y + (y0 - 86.0) * u, 60.0 * u, 48.0 * u), ink)
	draw_circle(at + Vector2(0, y0 - 86.0) * u, 31.0 * u, ink)
	draw_line(at + Vector2(0, y0 - 117.0) * u, at + Vector2(0, y0 - 138.0) * u, ink, 2.4 * u, true)
	draw_circle(at + Vector2(0, y0 - 132.0) * u, 3.0 * u, ink)
	draw_arc(at + Vector2(0, y0 - 86.0) * u, 30.0 * u, PI + 0.3, TAU - 0.3, 20, Pal.with_alpha(light, 0.36), 1.6 * u, true)
	for k: float in [-48.0, 48.0]:
		draw_rect(Rect2(at.x + (k - 14.0) * u, at.y + (y0 - 58.0) * u, 28.0 * u, 20.0 * u), ink)
		draw_circle(at + Vector2(k, y0 - 58.0) * u, 16.0 * u, ink)
		draw_line(at + Vector2(k, y0 - 74.0) * u, at + Vector2(k, y0 - 86.0) * u, ink, 1.8 * u, true)
	draw_rect(Rect2(at.x + 82.0 * u, at.y + (y0 - 96.0) * u, 15.0 * u, 58.0 * u), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(79, y0 - 96) * u, at + Vector2(100, y0 - 96) * u, at + Vector2(89.5, y0 - 112) * u]), ink)
	draw_rect(Rect2(at.x - 50.0 * u, at.y + (y0 - 8.0) * u, 100.0 * u, 14.0 * u), ink)
	for k in range(-3, 4):
		_lit_window(at + Vector2(float(k) * 13.5, y0 - 10.0) * u, u * 0.9, light, 0.5 + 0.1 * sin(_t * 1.2 + float(k)))
	_lit_window(at + Vector2(89.5, y0 - 46.0) * u, u * 0.85, light, 0.42)


## Notre-Dame: twin square towers, the spire, a rose window and buttresses.
func _notre_dame(at: Vector2, u: float, ink: Color, light: Color) -> void:
	draw_rect(Rect2(at.x - 74.0 * u, at.y - 92.0 * u, 148.0 * u, 92.0 * u), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-88, -92) * u, at + Vector2(0, -134) * u, at + Vector2(88, -92) * u]), ink)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -120) * u, at + Vector2(7, -120) * u, at + Vector2(0, -196) * u]), ink)
	draw_line(at + Vector2(0, -196) * u, at + Vector2(0, -214) * u, ink, 2.0 * u, true)
	for k: float in [-46.0, 46.0]:
		draw_rect(Rect2(at.x + (k - 21.0) * u, at.y - 156.0 * u, 42.0 * u, 66.0 * u), ink)
		for m in 3:
			draw_rect(Rect2(at.x + (k - 21.0 + float(m) * 15.5) * u, at.y - 164.0 * u, 9.0 * u, 9.0 * u), ink)
		for o: float in [-8.0, 8.0]:
			_lit_window(at + Vector2(k + o, -98.0) * u, u * 1.05, light, 0.44 + 0.08 * sin(_t * 1.1 + k + o))
	var rose := at + Vector2(0, -58.0) * u
	draw_circle(rose, 17.0 * u, Pal.with_alpha(light, 0.46 + 0.1 * sin(_t * 0.9)))
	draw_arc(rose, 17.0 * u, 0, TAU, 28, ink, 2.6 * u, true)
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.2
		draw_line(rose, rose + Vector2(cos(a), sin(a)) * 16.0 * u, ink, 1.5 * u, true)
	draw_circle(rose, 5.0 * u, ink)
	for k: float in [-46.0, 0.0, 46.0]:
		_lit_window(at + Vector2(k, 0.0) * u, u * 1.6, light, 0.42)
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var x := side * (92.0 + float(k) * 18.0)
			draw_line(at + Vector2(side * 74.0, -86.0 + float(k) * 16.0) * u, at + Vector2(x, -10.0) * u, ink, 2.4 * u, true)
			draw_rect(Rect2(at.x + (x - 3.0) * u, at.y - 34.0 * u, 6.0 * u, 34.0 * u), ink)
