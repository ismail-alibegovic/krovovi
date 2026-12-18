extends "res://scripts/gameplay/city_street_ground.gd"
## Decor only. Paris evening street: granite setts laid in running bond,
## smooth pale pavements with granite kerbs along the eaves, rusticated
## limestone bases, cast-iron candelabra lamps, plane trees in iron grilles,
## advertising columns and a few café tables. No collisions, no gameplay data.

const SETT_P := Color("62646b")
const SETT_P_LIGHT := Color("767780")
const JOINT_P := Color("3d3f47")
const PAVEMENT := Color("8a8682")
const PAVEMENT_LIGHT := Color("9d988f")
const KERB := Color("b3ab9c")
const LIMESTONE := Color("b6a78e")
const IRON_GREEN := Color("2c3632")
const LAMP_GLOW := Color("f6cd85")


func _init() -> void:
	plane_far = Color("434654").lerp(GROUND_DARK, .38)
	plane_near = Color("434654").lerp(GROUND_DARK, .78)
	plane_joint = Color(GROUND_DARK, .28)
	plane_shine = Color(KERB, .05)


func _prop_size(kind: String) -> Vector2:
	match kind:
		"lamp": return Vector2(16, 48)
		"tree": return Vector2(42, 56)
		"column": return Vector2(18, 46)
		"cafe": return Vector2(34, 20)
		"bench": return Vector2(30, 16)
	return super._prop_size(kind)


func _choose_prop(seed: int, distance: float) -> String:
	match seed % 8:
		0, 1, 6: return "tree"
		2, 7: return "lamp"
		3: return "cafe" if distance < 1.3 else "bench"
		4: return "column" if distance > 1.0 else "lamp"
		5: return "bench" if distance < 2.0 else "tree"
	return ""


func _draw_prop(ci: CanvasItem, kind: String, pos: Vector2, seed: int) -> void:
	match kind:
		"lamp": _lamp(ci, pos)
		"tree": _tree(ci, pos)
		"column": _column(ci, pos, seed)
		"cafe": _cafe(ci, pos, seed)
		"bench": _bench(ci, pos)


# ---------------------------------------------------------------------------
# Paving
# ---------------------------------------------------------------------------
func _paving(ci: CanvasItem) -> void:
	var rim := plane_far.lerp(KERB, .08)
	_draw_paved_bed(ci, rim, JOINT_P, Color(GROUND_DARK, .28))
	_draw_fringe(ci, SETT_P)
	for key: Vector2i in tiles:
		var kind: int = tiles[key]
		var p := _cell(key)
		var h := posmod(key.x * 71 + key.y * 97 + key.x * key.y * 17, 23)
		var hue := float(h) / 22.0
		if kind == 2:
			# Smooth pavement; a granite kerb where it meets the setts.
			_tile(ci, Rect2(p + Vector2(.008, .008), Vector2(STEP - .016, STEP - .016)), PAVEMENT.lerp(PAVEMENT_LIGHT, hue * .4))
			var right := key + Vector2i.RIGHT
			var down := key + Vector2i.DOWN
			if tiles.has(right) and int(tiles[right]) != 2:
				_tile(ci, Rect2(p + Vector2(STEP - .07, 0), Vector2(.07, STEP)), KERB)
			if tiles.has(down) and int(tiles[down]) != 2:
				_tile(ci, Rect2(p + Vector2(0, STEP - .07), Vector2(STEP, .07)), KERB)
			continue
		# Granite setts in running bond: two per cell along u, rows offset by
		# half a sett, low contrast so the street stays calm behind the roofs.
		var tone := SETT_P.lerp(SETT_P_LIGHT, hue * (.34 if kind == 1 else .22))
		var shift := STEP * .25 if posmod(key.y, 2) == 0 else 0.0
		for k in range(-1, 2):
			var x0 := maxf(p.x + shift + float(k) * STEP * .5 + .02, p.x + .02)
			var x1 := minf(p.x + shift + float(k + 1) * STEP * .5 - .02, p.x + STEP - .02)
			if x1 - x0 > .04:
				_tile(ci, Rect2(Vector2(x0, p.y + .03), Vector2(x1 - x0, STEP - .06)), tone.darkened(float(posmod(h + k, 3)) * .03))


## Rusticated limestone base: horizontal grooves, darker footing.
func _foundation(ci: CanvasItem, data: Dictionary) -> void:
	var r: Rect2 = data.rect
	for layer in [2, 1, 0]:
		var pad := float(layer) * .105
		_tile(ci, Rect2(r.position + Vector2(.05, .065), r.size + Vector2(.36 + pad, .30 + pad)), Color(.06, .065, .08, .18))
	var depth := minf(float(data.depth), -GRADE)
	var bottom := GRADE
	var top := maxf(bottom, float(data.z) - depth * .72)
	var c: Color = LIMESTONE.lerp(data.wall, .18)
	var l := Vector2(r.position.x, r.end.y)
	var e := Vector2(r.end.x, r.position.y)
	for side in 2:
		var a := l if side == 0 else r.end
		var b := r.end if side == 0 else e
		var col := c if side == 0 else c.darkened(.2)
		ci.draw_polygon(PackedVector2Array([_p(a, top), _p(b, top), _p(b, bottom), _p(a, bottom)]),
			PackedColorArray([Color(col, .6), Color(col, .6), col.darkened(.32), col.darkened(.32)]))
		ci.draw_colored_polygon(PackedVector2Array([_p(a, bottom + .09), _p(b, bottom + .09), _p(b, bottom), _p(a, bottom)]), Color(col.darkened(.45), .8))
		for k in 3:
			var z := bottom + .17 + float(k) * .11
			if z >= top:
				break
			ci.draw_line(_p(a, z), _p(b, z), Color(col.darkened(.38), .55), 1.3, true)
			ci.draw_line(_p(a, z + .015), _p(b, z + .015), Color(col.lightened(.25), .25), .8, true)


# ---------------------------------------------------------------------------
# Street furniture
# ---------------------------------------------------------------------------
## Cast-iron candelabra lamp: fluted base, slim shaft, crossbar, lantern.
func _lamp(ci: CanvasItem, g: Vector2) -> void:
	_light_pool(ci, g, 30.0, Color(.97, .75, .42))
	_contact(ci, g, 5.0)
	var pos := _p(g)
	var top := _p(g, GRADE + .86)
	ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-3.6, 0), pos + Vector2(3.6, 0), pos + Vector2(2, -9), pos + Vector2(-2, -9)]), IRON_GREEN)
	ci.draw_line(pos + Vector2(0, -9), top, IRON_GREEN, 1.9, true)
	ci.draw_line(top + Vector2(-4, 7), top + Vector2(4, 7), IRON_GREEN, 1.2, true)
	var lantern := PackedVector2Array([top + Vector2(-3.2, -9), top + Vector2(3.2, -9), top + Vector2(2.2, 0), top + Vector2(-2.2, 0)])
	ci.draw_circle(top + Vector2(0, -4.5), 10.0, Color(LAMP_GLOW, .11), true, -1, true)
	ci.draw_colored_polygon(lantern, LAMP_GLOW)
	ci.draw_polyline(lantern, Color(IRON_GREEN, .9), .8, true)
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-4.4, -9), top + Vector2(4.4, -9), top + Vector2(0, -13.5)]), IRON_GREEN)
	ci.draw_line(top + Vector2(0, -13.5), top + Vector2(0, -16), IRON_GREEN, 1.0, true)


## Plane tree in a round cast-iron grille.
func _tree(ci: CanvasItem, g: Vector2) -> void:
	var c := _p(g)
	ci.draw_set_transform(c, 0, Vector2(1, .5))
	ci.draw_circle(Vector2.ZERO, 11.0, Color("2a2c33"), true, -1, true)
	for k in 8:
		var a := float(k) * TAU / 8.0
		ci.draw_line(Vector2(cos(a), sin(a)) * 3.5, Vector2(cos(a), sin(a)) * 10.5, Color("4c4f57"), 1.0, true)
	ci.draw_arc(Vector2.ZERO, 11.0, 0, TAU, 20, Color("4c4f57"), 1.2, true)
	ci.draw_set_transform(Vector2.ZERO)
	_contact(ci, g + Vector2(.25, .15), 18.0, .2)
	var tip := _p(g, GRADE + .66)
	ci.draw_line(c, tip, Color("9c8f7f"), 3.0, true)
	ci.draw_line(c + Vector2(1.2, -3), tip + Vector2(1.2, 0), Color("c9bba4", .45), 1.0, true)
	for i in 11:
		var a := float(i) * 2.40
		var p := tip + Vector2(cos(a), sin(a) * .7) * sqrt(float(i)) * 4.2 + Vector2(0, -6)
		ci.draw_circle(p, 9.5 - float(i % 3), Color("55604b").lerp(Color("7d8662"), float((i * 5) % 11) / 13.0), true, -1, true)


## Advertising column: dark green drum, faded posters, small fringed dome.
func _column(ci: CanvasItem, g: Vector2, seed: int) -> void:
	_contact(ci, g, 11.0, .26)
	var base := _p(g)
	var h := 36.0
	var r := 6.5
	ci.draw_rect(Rect2(base + Vector2(-r, -h), Vector2(r * 2, h)), IRON_GREEN.lightened(.06))
	var posters := [Color("c9a46c"), Color("a85f50"), Color("d9ccb2"), Color("6c7b8e")]
	for k in 3:
		var col: Color = posters[(seed + k) % posters.size()]
		ci.draw_rect(Rect2(base + Vector2(-r + 1.2 + float(k) * 4.0, -h + 7), Vector2(3.6, h - 13)), Color(col, .78))
	ci.draw_rect(Rect2(base + Vector2(r - 2.2, -h), Vector2(2.2, h)), Color(0, 0, 0, .25))
	ci.draw_rect(Rect2(base + Vector2(-r - 1, -3), Vector2(r * 2 + 2, 3)), IRON_GREEN)
	ci.draw_rect(Rect2(base + Vector2(-r - 1.4, -h - 2), Vector2(r * 2 + 2.8, 3)), IRON_GREEN)
	var dome := PackedVector2Array()
	for i in 9:
		var a := PI + PI * float(i) / 8.0
		dome.append(base + Vector2(0, -h - 2) + Vector2(cos(a) * (r + .6), sin(a) * 6.0))
	ci.draw_colored_polygon(dome, IRON_GREEN)
	ci.draw_line(base + Vector2(0, -h - 8), base + Vector2(0, -h - 11), IRON_GREEN, 1.2, true)


## Two bistro tables with chairs under a warm café glow.
func _cafe(ci: CanvasItem, g: Vector2, seed: int) -> void:
	_light_pool(ci, g, 24.0, Color(.96, .72, .40))
	for k in 2:
		var q := g + Vector2(float(k) * .36 - .18, float(k) * .12)
		_contact(ci, q, 6.0, .2)
		var p := _p(q)
		ci.draw_line(p, p + Vector2(0, -8), Color("2a2b2f"), 1.2, true)
		ci.draw_set_transform(p + Vector2(0, -8.5), 0, Vector2(1, .45))
		ci.draw_circle(Vector2.ZERO, 4.6, Color("c9c2b2"), true, -1, true)
		ci.draw_set_transform(Vector2.ZERO)
		for s in [-1, 1]:
			var chair := p + Vector2(float(s) * 6.5, 1)
			var rattan := Color("8c6a48") if (seed + k) % 2 == 0 else Color("6d4f3a")
			ci.draw_rect(Rect2(chair + Vector2(-2.3, -6), Vector2(4.6, 1.5)), rattan)
			ci.draw_line(chair + Vector2(float(s) * 2.2, -6), chair + Vector2(float(s) * 2.6, -12), rattan, 1.3, true)
			ci.draw_line(chair + Vector2(-2, -5), chair + Vector2(-2.2, 0), Color("2a2b2f"), .9, true)
			ci.draw_line(chair + Vector2(2, -5), chair + Vector2(2.2, 0), Color("2a2b2f"), .9, true)
		ci.draw_circle(p + Vector2(0, -10.5), 1.2, LAMP_GLOW, true, -1, true)


## Slatted public bench with cast-iron ends.
func _bench(ci: CanvasItem, g: Vector2) -> void:
	_contact(ci, g, 10.0, .22)
	var a := g + Vector2(-.22, 0)
	var b := g + Vector2(.22, 0)
	var wood := Color("3e5048")
	for k in 3:
		var z := GRADE + .14 + float(k) * .035
		ci.draw_line(_p(a, z), _p(b, z), wood.lightened(float(k) * .06), 1.6, true)
	for k in 2:
		var z := GRADE + .24 + float(k) * .05
		ci.draw_line(_p(a + Vector2(0, -.05), z), _p(b + Vector2(0, -.05), z), wood.lightened(.04), 1.4, true)
	for q in [a, b]:
		ci.draw_line(_p(q), _p(q, GRADE + .3), IRON_GREEN, 1.6, true)
