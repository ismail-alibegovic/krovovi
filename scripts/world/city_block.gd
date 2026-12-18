class_name CityBlock
extends Node2D
## The street and lower neighbouring buildings around one gameplay rooftop.
##
## Purely visual. A CityBlock is a child of its Rooftop (so it moves and is
## freed with it) but uses absolute z-indices far below every gameplay roof:
## nothing here can ever cover a rooftop, the cat or a landing mark.
## Neighbours ("infill") are always lower than the gameplay roof, carry
## pitched or domed roofs (never a flat, landable-looking top) and are only
## placed where the isometric painter's order stays correct against every
## gameplay roof known to the game.

const STREET_Z := -3000
const INFILL_Z := -2000
const LOW_MARGIN := 1.35

var roof: Rooftop
var city := "sarajevo"
var lit_chance := 0.4
var _street: Node2D
var _infill: Array[InfillBuilding] = []


func setup(p_roof: Rooftop, known: Array) -> void:
	roof = p_roof
	city = roof.def.city_detail if not roof.def.city_detail.is_empty() else "sarajevo"
	_street = Node2D.new()
	_street.name = "Street"
	_street.z_as_relative = false
	_street.z_index = STREET_Z
	_street.draw.connect(_draw_street)
	add_child(_street)
	_place_infill(known)


## Footprint in world ground coordinates.
static func footprint(center: Vector2, hw: float, hd: float) -> Rect2:
	return Rect2(center.x - hw, center.y - hd, hw * 2.0, hd * 2.0)


## True when building [param f] may be drawn underneath gameplay roof [param g]
## without breaking painter's order: they must not overlap, and if their
## screen columns overlap, f must lie behind g.
static func behind_or_beside(f: Rect2, g: Rect2, margin: float = 0.3) -> bool:
	if f.grow(margin).intersects(g):
		return false
	var fx0 := f.position.x - f.end.y
	var fx1 := f.end.x - f.position.y
	var gx0 := g.position.x - g.end.y
	var gx1 := g.end.x - g.position.y
	if fx1 <= gx0 or fx0 >= gx1:
		return true
	return f.end.x <= g.position.x + 0.001 or f.end.y <= g.position.y + 0.001


func _place_infill(known: Array) -> void:
	var g := roof.geometry
	var hw := roof.def.width * 0.5
	var hd := roof.def.depth * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 90001 + g.step_index * 7919 + city.hash() % 977
	var c := g.center
	var candidates: Array[Vector2] = []
	var sizes: Array[Vector2] = []
	for i in 7:
		sizes.append(Vector2(rng.randf_range(1.5, 3.0), rng.randf_range(1.5, 3.0)))
	var gap := rng.randf_range(0.3, 0.55)
	candidates.append(Vector2(c.x - hw - gap - sizes[0].x * 0.5, c.y + rng.randf_range(-hd, hd * 0.4)))
	candidates.append(Vector2(c.x + rng.randf_range(-hw, hw * 0.4), c.y - hd - gap - sizes[1].y * 0.5))
	candidates.append(Vector2(c.x - hw - gap - sizes[2].x * 0.5, c.y - hd - gap - sizes[2].y * 0.5))
	candidates.append(Vector2(c.x - hw - gap - sizes[3].x * 0.5, c.y + hd + gap + sizes[3].y * 0.5))
	candidates.append(Vector2(c.x + hw + gap + sizes[4].x * 0.5, c.y - hd - gap - sizes[4].y * 0.5))
	candidates.append(Vector2(c.x - hw - gap * 2.0 - sizes[5].x * 1.5, c.y + rng.randf_range(-hd, hd)))
	candidates.append(Vector2(c.x + rng.randf_range(-hw, hw), c.y - hd - gap * 2.0 - sizes[6].y * 1.5))
	for i in candidates.size():
		var size := sizes[i]
		var rect := Rect2(candidates[i] - size * 0.5, size)
		if not _fits(rect, known):
			continue
		var b := InfillBuilding.new()
		b.city = city
		b.hw = size.x * 0.5
		b.hd = size.y * 0.5
		b.top_z = g.elevation - rng.randf_range(LOW_MARGIN, LOW_MARGIN + 1.3) - (0.5 if i >= 3 else 0.0)
		b.arch_index = rng.randi_range(0, CityStyle.archetype_count(city) - 1)
		b.roof_kind = rng.randi_range(0, 3)
		b.seed_value = rng.randi()
		b.lit_chance = lit_chance * 0.7
		b.ground_center = candidates[i] - c
		b.z_as_relative = false
		b.z_index = INFILL_Z + posmod(int((candidates[i].x + candidates[i].y) * 6.0), 900)
		# Local to the roof: the roof node sits at the projected roof centre.
		b.position = Iso.project(candidates[i] - c, b.top_z - g.elevation)
		add_child(b)
		_infill.append(b)


func _fits(rect: Rect2, known: Array) -> bool:
	for entry in known:
		var other: RooftopGeometry = entry
		if other == null:
			continue
		var g_rect := footprint(other.center, other.def.width * 0.5, other.def.depth * 0.5)
		if not behind_or_beside(rect, g_rect):
			return false
	for existing in _infill:
		if existing.footprint_world(roof.geometry.center).grow(0.15).intersects(rect):
			return false
	return true


## Remove neighbours that a later gameplay roof would make wrong.
func reconcile(other: RooftopGeometry) -> void:
	var g_rect := footprint(other.center, other.def.width * 0.5, other.def.depth * 0.5)
	for b in _infill.duplicate():
		if not is_instance_valid(b):
			continue
		var f: Rect2 = b.footprint_world(roof.geometry.center)
		if not behind_or_beside(f, g_rect):
			_infill.erase(b)
			# It may be on screen: fade it out rather than pop.
			var fade := b.create_tween()
			fade.tween_property(b, "modulate:a", 0.0, 0.4)
			fade.tween_callback(b.queue_free)


func infill_count() -> int:
	return _infill.size()


## Ground-space footprints of the neighbours (world coordinates), for tests.
func infill_footprints() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b in _infill:
		if is_instance_valid(b):
			out.append(b.footprint_world(roof.geometry.center))
	return out


func _draw_street() -> void:
	var g := roof.geometry
	var hw := roof.def.width * 0.5
	var hd := roof.def.depth * 0.5
	var z := -(g.elevation + FacadePainter.STREET_Z)
	var pal := CityStyle.palette(city)
	var road: Color = (pal.street as Color).lerp(pal.haze, 0.45)
	var walk := road.lerp(Color("6a6684"), 0.3)
	var lamp: Color = pal.lamp
	var r := 6.0
	_street.draw_colored_polygon(_ground_quad(-hw - r, -hd - r, hw + r, hd + r, z), road)
	# Pavement around the building.
	var p := 0.55
	_street.draw_colored_polygon(_ground_quad(-hw - p, -hd - p, hw + p, hd + p, z), walk)
	_street.draw_colored_polygon(_ground_quad(-hw - 0.05, -hd - 0.05, hw + 0.05, hd + 0.05, z), road.darkened(0.3))
	# Kerb highlight on the near edges.
	_street.draw_polyline(PackedVector2Array([Iso.project(Vector2(-hw - p, hd + p), z), Iso.project(Vector2(hw + p, hd + p), z), Iso.project(Vector2(hw + p, -hd - p), z)]), Color(1, 0.9, 0.75, 0.12), 2.0, true)
	# Street lamps with warm pools of light.
	for corner in [Vector2(hw + p * 0.6, hd + p * 0.6), Vector2(-hw - p * 0.6, hd + p * 0.6)]:
		var base := Iso.project(corner, z)
		var top := Iso.project(corner, z + 1.25)
		_street.draw_set_transform(base, 0.0, Vector2(1.0, 0.5))
		_street.draw_circle(Vector2.ZERO, 70.0, Color(lamp, 0.06))
		_street.draw_circle(Vector2.ZERO, 38.0, Color(lamp, 0.08))
		_street.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_street.draw_line(base, top, Color("0d1020"), 2.4, true)
		_street.draw_circle(top, 9.0, Color(lamp, 0.25))
		_street.draw_circle(top, 3.4, lamp)


func _ground_quad(u0: float, v0: float, u1: float, v1: float, z: float) -> PackedVector2Array:
	return PackedVector2Array([Iso.project(Vector2(u0, v0), z), Iso.project(Vector2(u1, v0), z), Iso.project(Vector2(u1, v1), z), Iso.project(Vector2(u0, v1), z)])


# ---------------------------------------------------------------------------
class InfillBuilding:
	extends Node2D
	## A lower neighbour: city facade (low detail) plus a pitched, hipped,
	## mansard or domed roof. Never flat on top.
	var city := "sarajevo"
	var hw := 1.0
	var hd := 1.0
	var top_z := -1.5
	var arch_index := 0
	var roof_kind := 0
	var seed_value := 1
	var lit_chance := 0.3
	## Ground offset from the parent roof's centre (survives Endless rebasing).
	var ground_center := Vector2.ZERO

	func footprint_world(roof_center: Vector2) -> Rect2:
		var c := roof_center + ground_center
		return Rect2(c.x - hw, c.y - hd, hw * 2.0, hd * 2.0)

	func _draw() -> void:
		var arch := CityStyle.archetype(city, arch_index)
		var haze: Color = CityStyle.palette(city).haze
		var painter := FacadePainter.new().setup(self, hw, hd, top_z + FacadePainter.STREET_Z, arch, city, seed_value)
		painter.lod = 1
		# Lower than every gameplay roof, so deeper in the night fog.
		painter.distance_haze = 0.55
		painter.lit_chance = lit_chance
		painter.paint()
		var roof_cols: Array = CityStyle.roof_colors(str(arch.get("roof", "terracotta")))
		var light: Color = (roof_cols[0] as Color).lerp(haze, 0.6)
		var dark: Color = (roof_cols[1] as Color).lerp(haze, 0.7)
		match city:
			"istanbul":
				if roof_kind == 0 and minf(hw, hd) > 0.9:
					_dome(light, dark)
				else:
					_hip(0.75, light, dark)
			"paris":
				_mansard(light, dark)
			_:
				_hip(0.85 if roof_kind % 2 == 0 else 0.6, light, dark)

	func _p(u: float, v: float, z: float) -> Vector2:
		return Iso.project(Vector2(u, v), z)

	func _hip(rise: float, light: Color, dark: Color) -> void:
		var along_u := hw >= hd
		var r0: Vector2
		var r1: Vector2
		if along_u:
			r0 = _p(-hw + hd, 0.0, rise)
			r1 = _p(hw - hd, 0.0, rise)
		else:
			r0 = _p(0.0, -hd + hw, rise)
			r1 = _p(0.0, hd - hw, rise)
		var T := _p(-hw, -hd, 0)
		var R := _p(hw, -hd, 0)
		var B := _p(hw, hd, 0)
		var L := _p(-hw, hd, 0)
		if along_u:
			draw_colored_polygon(PackedVector2Array([T, R, r1, r0]), dark.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([L, T, r0]), dark)
			draw_colored_polygon(PackedVector2Array([L, B, r1, r0]), light)
			draw_colored_polygon(PackedVector2Array([B, R, r1]), dark.lerp(light, 0.35))
		else:
			draw_colored_polygon(PackedVector2Array([L, T, r0, r1]), dark)
			draw_colored_polygon(PackedVector2Array([T, R, r0]), dark.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([L, B, r1]), light)
			draw_colored_polygon(PackedVector2Array([B, R, r0, r1]), dark.lerp(light, 0.35))
		draw_line(r0, r1, light.lightened(0.18), 1.6, true)
		draw_polyline(PackedVector2Array([L, B, R]), Color(0.08, 0.08, 0.14, 0.5), 1.6, true)

	func _mansard(light: Color, dark: Color) -> void:
		var i := minf(0.32, minf(hw, hd) * 0.3)
		var h := 0.75
		var T := _p(-hw, -hd, 0)
		var R := _p(hw, -hd, 0)
		var B := _p(hw, hd, 0)
		var L := _p(-hw, hd, 0)
		var t := _p(-hw + i, -hd + i, h)
		var r := _p(hw - i, -hd + i, h)
		var b := _p(hw - i, hd - i, h)
		var l := _p(-hw + i, hd - i, h)
		draw_colored_polygon(PackedVector2Array([L, T, t, l]), dark)
		draw_colored_polygon(PackedVector2Array([T, R, r, t]), dark.darkened(0.12))
		draw_colored_polygon(PackedVector2Array([L, B, b, l]), light)
		draw_colored_polygon(PackedVector2Array([B, R, r, b]), dark.lerp(light, 0.3))
		# Shallow hipped cap (never a flat terrace).
		var cap := 0.28
		var c0 := _p((-hw + i + hw - i) * 0.5 - (hw - i) * 0.4, 0.0, h + cap)
		var c1 := _p((hw - i) * 0.4, 0.0, h + cap)
		draw_colored_polygon(PackedVector2Array([t, r, c1, c0]), dark.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([l, b, c1, c0]), light.darkened(0.05))
		draw_colored_polygon(PackedVector2Array([l, t, c0]), dark.darkened(0.05))
		draw_colored_polygon(PackedVector2Array([b, r, c1]), dark.lerp(light, 0.25))
		# Chimney stack with pots.
		var base := Vector2(-hw * 0.5, -hd * 0.3)
		var s0 := _p(base.x, base.y + 0.12, h + 0.2)
		var s1 := _p(base.x + 0.5, base.y + 0.12, h + 0.2)
		draw_colored_polygon(PackedVector2Array([s0, s1, s1 + Vector2(0, -30), s0 + Vector2(0, -30)]), Color("8e5444").lerp(Color("2b3050"), 0.35))
		for k in 3:
			var q := s0.lerp(s1, 0.2 + 0.3 * float(k)) + Vector2(0, -34)
			draw_rect(Rect2(q - Vector2(2, 4), Vector2(4, 8)), Color("b06a4f").lerp(Color("2b3050"), 0.3))
		draw_polyline(PackedVector2Array([L, B, R]), Color(0.08, 0.08, 0.14, 0.5), 1.6, true)

	func _dome(light: Color, dark: Color) -> void:
		_hip(0.25, light, dark)
		var c := _p(0.0, 0.0, 0.25)
		var rx := minf(hw, hd) * Iso.UNIT * 0.85
		var pts := PackedVector2Array()
		for k in 17:
			var a := PI + PI * float(k) / 16.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * 0.85))
		draw_colored_polygon(pts, dark.lerp(light, 0.5))
		var hl := PackedVector2Array()
		for k in 9:
			var a2 := PI + PI * 0.5 * float(k) / 8.0
			hl.append(c + Vector2(cos(a2) * rx * 0.9, sin(a2) * rx * 0.8))
		hl.append(c)
		draw_colored_polygon(hl, Color(light.lightened(0.15), 0.55))
		draw_line(c + Vector2(0, -rx * 0.85), c + Vector2(0, -rx * 0.85 - 16), dark.darkened(0.3), 2.0, true)
		draw_circle(c + Vector2(0, -rx * 0.85 - 18), 2.6, Color("f4c77d"))
