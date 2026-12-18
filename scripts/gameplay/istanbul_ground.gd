extends "res://scripts/gameplay/city_street_ground.gd"
## Decor only. Istanbul evening street: rounded basalt cobbles (the steep old
## town lanes), pale limestone eave walks, cut-stone house bases, Ottoman
## lantern posts, cypress and plane trees, potted geraniums and small marble
## wall fountains. No collisions, no gameplay data.

const BASALT := Color("5d5753")
const BASALT_LIGHT := Color("7b7066")
const LIME := Color("a3927a")
const LIME_LIGHT := Color("bba887")
const JOINT := Color("3a3434")
const BASE_STONE := Color("8d7a66")
const LANTERN := Color("f2b36b")
const IRON := Color("2f2a2c")


func _init() -> void:
	plane_far = Color("4a403f").lerp(GROUND_DARK, .40)
	plane_near = Color("4a403f").lerp(GROUND_DARK, .78)
	plane_joint = Color(GROUND_DARK, .26)
	plane_shine = Color(LIME, .05)


func _prop_size(kind: String) -> Vector2:
	match kind:
		"lamp": return Vector2(14, 40)
		"cypress": return Vector2(16, 62)
		"plane": return Vector2(40, 50)
		"pots": return Vector2(24, 16)
		"fountain": return Vector2(30, 30)
	return super._prop_size(kind)


func _choose_prop(seed: int, distance: float) -> String:
	match seed % 8:
		0: return "pots"
		1, 2: return "fountain" if distance > 1.0 and seed % 3 == 0 else "lamp"
		3, 6: return "cypress"
		4: return "plane"
		5: return "lamp"
		7: return "pots" if distance < 1.2 else "plane"
	return ""


func _draw_prop(ci: CanvasItem, kind: String, pos: Vector2, seed: int) -> void:
	match kind:
		"lamp": _lamp(ci, pos)
		"tree": _plane_tree(ci, pos, seed) if seed % 2 == 0 else _cypress(ci, pos, seed)
		"cypress": _cypress(ci, pos, seed)
		"plane": _plane_tree(ci, pos, seed)
		"pots": _pots(ci, pos, seed)
		"fountain": _fountain(ci, pos)


# ---------------------------------------------------------------------------
# Paving
# ---------------------------------------------------------------------------
func _paving(ci: CanvasItem) -> void:
	var rim := plane_far.lerp(LIME, .10)
	_draw_paved_bed(ci, rim, JOINT, Color(GROUND_DARK, .28))
	_draw_fringe(ci, BASALT)
	for key: Vector2i in tiles:
		var kind: int = tiles[key]
		var p := _cell(key)
		var h := posmod(key.x * 71 + key.y * 97 + key.x * key.y * 17, 23)
		var hue := float(h) / 22.0
		if kind == 2:
			# Limestone slabs along the eaves, laid in pairs.
			var slab := LIME.lerp(LIME_LIGHT, hue * .55)
			_tile(ci, Rect2(p + Vector2(.022, .022), Vector2(STEP - .044, STEP - .044)), slab)
			var right := key + Vector2i.RIGHT
			var down := key + Vector2i.DOWN
			if tiles.has(right) and int(tiles[right]) != 2:
				ci.draw_line(_p(p + Vector2(STEP, 0)), _p(p + Vector2(STEP, STEP)), Color(LIME_LIGHT, .7), 1.3, true)
			if tiles.has(down) and int(tiles[down]) != 2:
				ci.draw_line(_p(p + Vector2(0, STEP)), _p(p + Vector2(STEP, STEP)), Color(LIME_LIGHT, .7), 1.3, true)
			continue
		# Rounded cobbles: two stones per cell with jittered corners.
		var stone := BASALT.lerp(BASALT_LIGHT, hue * (.48 if kind == 1 else .30))
		for half in 2:
			var j := posmod(h * 7 + half * 13 + key.x, 11)
			var o := Vector2(float(j % 3) * .012, float(j % 4) * .010)
			var a := p + Vector2(.035, .035 + float(half) * STEP * .5) + o
			var size := Vector2(STEP - .07, STEP * .5 - .06)
			var pts := PackedVector2Array([
				_p(a + Vector2(.02, 0)), _p(a + Vector2(size.x - .02, 0)), _p(a + Vector2(size.x, .02)),
				_p(a + Vector2(size.x, size.y - .02)), _p(a + Vector2(size.x - .02, size.y)),
				_p(a + Vector2(.02, size.y)), _p(a + Vector2(0, size.y - .02)), _p(a + Vector2(0, .02))])
			ci.draw_colored_polygon(pts, stone.darkened(float(half) * .05))
			if (h + half) % 3 == 0:
				ci.draw_line(_p(a + Vector2(.03, .01)), _p(a + Vector2(size.x - .05, .01)), Color(BASALT_LIGHT.lightened(.25), .45), 1.0, true)


func _foundation(ci: CanvasItem, data: Dictionary) -> void:
	var r: Rect2 = data.rect
	for layer in [2, 1, 0]:
		var pad := float(layer) * .105
		_tile(ci, Rect2(r.position + Vector2(.05, .065), r.size + Vector2(.36 + pad, .30 + pad)), Color(.07, .06, .07, .18))
	var depth := minf(float(data.depth), -GRADE)
	var bottom := GRADE
	var top := maxf(bottom, float(data.z) - depth * .72)
	var c: Color = BASE_STONE.lerp(data.wall, .20)
	var l := Vector2(r.position.x, r.end.y)
	var e := Vector2(r.end.x, r.position.y)
	_ashlar(ci, l, r.end, top, bottom, c)
	_ashlar(ci, r.end, e, top, bottom, c.darkened(.2))


## Cut-stone base: courses with staggered vertical joints.
func _ashlar(ci: CanvasItem, a: Vector2, b: Vector2, top: float, bottom: float, c: Color) -> void:
	ci.draw_polygon(PackedVector2Array([_p(a, top), _p(b, top), _p(b, bottom), _p(a, bottom)]),
		PackedColorArray([Color(c, .58), Color(c, .58), c.darkened(.36), c.darkened(.36)]))
	var joint := Color(c.darkened(.42), .6)
	var length := a.distance_to(b)
	for row in 3:
		var z0 := bottom + .07 + float(row) * .13
		if z0 >= top:
			break
		ci.draw_line(_p(a, z0), _p(b, z0), joint, 1.0, true)
		var z1 := minf(z0 + .13, top)
		var s := .18 + float(row % 2) * .2
		while s < length:
			var q := a.lerp(b, s / length)
			ci.draw_line(_p(q, z0), _p(q, z1), joint, .9, true)
			s += .42


# ---------------------------------------------------------------------------
# Street furniture
# ---------------------------------------------------------------------------
func _lamp(ci: CanvasItem, g: Vector2) -> void:
	_light_pool(ci, g, 26.0, Color(.95, .62, .30))
	_contact(ci, g, 5.0)
	var pos := _p(g)
	var top := _p(g, GRADE + .70)
	ci.draw_line(pos, top, IRON, 2.2, true)
	ci.draw_rect(Rect2(pos - Vector2(3, 2.5), Vector2(6, 3)), IRON)
	# Swan-neck bracket and a hexagonal lantern under a small lead dome.
	var hook := top + Vector2(7, -2)
	ci.draw_polyline(PackedVector2Array([top, top + Vector2(3, -4), hook + Vector2(0, -2), hook]), IRON, 1.6, true)
	var lantern := Rect2(hook + Vector2(-3.2, 0), Vector2(6.4, 7.5))
	ci.draw_circle(lantern.get_center(), 9.0, Color(LANTERN, .10), true, -1, true)
	ci.draw_rect(lantern, LANTERN)
	ci.draw_line(lantern.position + Vector2(3.2, 0), lantern.position + Vector2(3.2, 7.5), Color(IRON, .7), .8)
	ci.draw_colored_polygon(PackedVector2Array([hook + Vector2(-4.2, .3), hook + Vector2(4.2, .3), hook + Vector2(0, -4)]), IRON)
	ci.draw_line(hook + Vector2(0, -4), hook + Vector2(0, -6.5), IRON, 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([lantern.position + Vector2(-1, 7.5), lantern.end + Vector2(1, 0), lantern.end + Vector2(-3.2, 3)]), IRON)


func _cypress(ci: CanvasItem, g: Vector2, seed: int) -> void:
	_contact(ci, g, 9.0, .26)
	var base := _p(g)
	var height := 52.0 + float(seed % 4) * 4.0
	var dark := Color("2e3d36")
	var mid := Color("3f5246")
	var light := Color("5b6c55")
	ci.draw_line(base, base + Vector2(0, -6), Color("4f4038"), 2.4, true)
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var w := sin(t * PI) * (6.5 + 1.2 * (1.0 - t)) * (0.6 + 0.4 * sqrt(t))
		pts.append(base + Vector2(-w, -6 - height * (1.0 - t)))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		var w := sin(t * PI) * (6.5 + 1.2 * (1.0 - t)) * (0.6 + 0.4 * sqrt(t))
		pts.append(base + Vector2(w, -6 - height * (1.0 - t)))
	ci.draw_colored_polygon(pts, mid)
	# Shadow side away from the dusk sun, and a few lit tufts.
	var shade := PackedVector2Array([base + Vector2(0, -6 - height), base + Vector2(4.5, -6 - height * .5), base + Vector2(0, -6)])
	ci.draw_colored_polygon(shade, dark)
	for k in 4:
		var y := -12.0 - height * (.15 + .2 * float(k))
		ci.draw_circle(base + Vector2(-2.5 + float(k % 2), y), 1.6, Color(light, .55), true, -1, true)


func _plane_tree(ci: CanvasItem, g: Vector2, seed: int) -> void:
	_contact(ci, g, 17.0, .24)
	var base := _p(g)
	var tip := _p(g, GRADE + .58)
	ci.draw_line(base, tip, Color("8b7a69"), 3.0, true)
	ci.draw_line(base + Vector2(1, 0), tip + Vector2(1, 0), Color("b3a08a", .5), 1.0, true)
	for i in 10:
		var a := float(i + seed % 3) * 2.40
		var p := tip + Vector2(cos(a), sin(a) * .66) * sqrt(float(i)) * 4.0 + Vector2(0, -4)
		var tone := Color("4b5a45").lerp(Color("788458"), float((i * 7 + seed) % 11) / 14.0)
		ci.draw_circle(p, 9.0 - float(i % 3), tone, true, -1, true)


func _pots(ci: CanvasItem, g: Vector2, seed: int) -> void:
	var count := 2 + seed % 2
	for k in count:
		var q := g + Vector2(float(k) * .17 - .12, float(k % 2) * .09)
		_contact(ci, q, 4.0, .2)
		var p := _p(q)
		var clay := Color("a8624a").lerp(Color("c27c58"), float(k) * .3)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -8), p + Vector2(4, -8), p + Vector2(3, 0), p + Vector2(-3, 0)]), clay)
		ci.draw_rect(Rect2(p + Vector2(-4.6, -9), Vector2(9.2, 1.6)), clay.lightened(.15))
		for f in 5:
			var a := float(f + k) * 1.3
			ci.draw_circle(p + Vector2(cos(a) * 3.5, -11 + sin(a) * 1.8), 2.6, Color("4a5c41"), true, -1, true)
		for f in 3:
			var a := float(f * 2 + k) * 1.1
			ci.draw_circle(p + Vector2(cos(a) * 3.0, -12.5 + sin(a) * 1.4), 1.3, Color("d4574a") if (seed + f) % 3 else Color("e48a8c"), true, -1, true)


## Small marble street fountain (wall çeşme type) with a pointed niche.
func _fountain(ci: CanvasItem, g: Vector2) -> void:
	_contact(ci, g, 14.0, .24)
	var w := .26
	var a := g + Vector2(-w, 0)
	var b := g + Vector2(w, 0)
	var marble := Color("cfc3ae")
	var shade := Color("a49883")
	var h := .50
	ci.draw_polygon(PackedVector2Array([_p(a, GRADE + h), _p(b, GRADE + h), _p(b), _p(a)]),
		PackedColorArray([marble, marble, shade, shade]))
	var side := g + Vector2(w, -.16)
	ci.draw_colored_polygon(PackedVector2Array([_p(b, GRADE + h), _p(side, GRADE + h), _p(side), _p(b)]), shade.darkened(.1))
	ci.draw_colored_polygon(PackedVector2Array([_p(a, GRADE + h), _p(b, GRADE + h), _p(side, GRADE + h), _p(side + Vector2(-2 * w, 0), GRADE + h)]), marble.lightened(.12))
	# Pointed arch niche, spout and basin lip.
	var c := _p(g, GRADE + .1)
	var niche := PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-5, -11), c + Vector2(0, -17), c + Vector2(5, -11), c + Vector2(5, 0)])
	ci.draw_colored_polygon(niche, Color("6e6458"))
	ci.draw_polyline(niche, Color(marble.lightened(.2), .8), 1.0, true)
	ci.draw_line(c + Vector2(0, -8), c + Vector2(0, -3), Color("c9a46c"), 1.4, true)
	ci.draw_rect(Rect2(_p(g) + Vector2(-9, -4), Vector2(18, 3)), shade.darkened(.15))
