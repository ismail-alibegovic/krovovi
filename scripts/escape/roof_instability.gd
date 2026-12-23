class_name RoofInstability
extends Node2D
## Diegetic cracking, tile tremor, falling edge masonry debris, dust puffs, and
## natural collapse animation for a single unstable rooftop in Rooftop Escape.
##
## Design constraints:
##   - Attached as a child of the specific Rooftop node: NEVER deforms adjoining
##     buildings and NEVER disturbs CameraRig.
##   - Communicates urgency through cracks, falling edge chips, dust, subtle
##     local roof shake, and audio/haptics rather than a big countdown number.
##   - Honors UiTokens.reduced_motion(): disables shake & falling debris motion,
##     showing clear high-contrast fracture seams + subtle diegetic arc instead.

const MAX_CHIPS := 26
const COLLAPSE_DURATION := 0.72

enum Phase { SAFE, UNSTABLE, COLLAPSING, GONE }

var phase: Phase = Phase.SAFE
var urgency: float = 0.0
var grace_remaining: float = 0.0

var _roof: Rooftop
var _base_pos: Vector2 = Vector2.ZERO
var _has_base := false
var _cracks: Array[PackedVector2Array] = []
var _chips: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _chip_accum := 0.0
var _collapse_t := 0.0
var _shake_offset := Vector2.ZERO


func setup(roof: Rooftop, seed_salt: int) -> void:
	_roof = roof
	_base_pos = roof.position
	_has_base = true
	_rng.seed = 4409 + seed_salt * 997
	z_index = 6
	_build_crack_paths()
	reset_safe()


func sync_base_position(new_base: Vector2) -> void:
	_base_pos = new_base
	_has_base = true


func reset_safe(calm_grace: float = 0.0) -> void:
	phase = Phase.SAFE
	urgency = 0.0
	grace_remaining = maxf(0.0, calm_grace)
	_collapse_t = 0.0
	_chip_accum = 0.0
	_chips.clear()
	_shake_offset = Vector2.ZERO
	if is_instance_valid(_roof) and _has_base:
		_roof.position = _base_pos
		_roof.modulate = Color.WHITE
		_roof.visible = true
	queue_redraw()


func activate_unstable() -> void:
	if phase == Phase.COLLAPSING or phase == Phase.GONE:
		return
	phase = Phase.UNSTABLE
	urgency = maxf(urgency, 0.02)
	_spawn_edge_chips(3, 0.7)
	queue_redraw()


func set_urgency(u: float) -> void:
	urgency = clampf(u, 0.0, 1.0)
	if phase == Phase.SAFE and urgency > 0.0:
		phase = Phase.UNSTABLE
	queue_redraw()


func trigger_collapse() -> void:
	if phase == Phase.COLLAPSING or phase == Phase.GONE:
		return
	phase = Phase.COLLAPSING
	urgency = 1.0
	_collapse_t = 0.0
	_shake_offset = Vector2.ZERO
	if not UiTokens.reduced_motion():
		_spawn_edge_chips(14, 1.35)
	queue_redraw()


func _build_crack_paths() -> void:
	_cracks.clear()
	if not is_instance_valid(_roof) or _roof.def == null:
		return
	var hw := _roof.def.width * 0.44
	var hd := _roof.def.depth * 0.44
	# 5 deterministic jagged fracture seams radiating from roof rim inward.
	var starts: Array[Vector2] = [
		Vector2(-hw, hd * 0.45),
		Vector2(hw * 0.55, hd),
		Vector2(hw, -hd * 0.30),
		Vector2(-hw * 0.40, -hd),
		Vector2(hw * 0.15, hd * 0.88),
	]
	for s: Vector2 in starts:
		var pts := PackedVector2Array()
		var cur: Vector2 = s
		var toward: Vector2 = (-s * 0.62) + Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35))
		pts.append(Iso.project(cur))
		for seg in range(1, 5):
			var f := float(seg) / 4.0
			var jitter := Vector2(_rng.randf_range(-0.18, 0.18), _rng.randf_range(-0.18, 0.18))
			var p := cur.lerp(toward, f) + jitter
			p.x = clampf(p.x, -hw, hw)
			p.y = clampf(p.y, -hd, hd)
			pts.append(Iso.project(p))
		_cracks.append(pts)


func _spawn_edge_chips(count: int, speed_scale: float) -> void:
	if UiTokens.reduced_motion() or not is_instance_valid(_roof) or _roof.def == null:
		return
	var hw := _roof.def.width * 0.48
	var hd := _roof.def.depth * 0.48
	for _i in count:
		if _chips.size() >= MAX_CHIPS:
			break
		# Spawn along visible south or east roof rim so chips visibly break off edges.
		var edge := Vector2(_rng.randf_range(-hw, hw), hd) if _rng.randf() < 0.55 else Vector2(hw, _rng.randf_range(-hd, hd))
		var pos := Iso.project(edge)
		var is_dust := _rng.randf() < 0.38
		_chips.append({
			"pos": pos,
			"vel": Vector2(_rng.randf_range(-26.0, 26.0), _rng.randf_range(-28.0, 12.0)) * speed_scale,
			"life": 0.0,
			"max_life": _rng.randf_range(0.42, 0.78),
			"size": _rng.randf_range(3.2, 6.4) if not is_dust else _rng.randf_range(4.5, 8.5),
			"dust": is_dust,
			"col": Color("b86f54") if _rng.randf() < 0.6 else Color("8b7d72"),
		})


func _process(delta: float) -> void:
	if phase == Phase.SAFE and _chips.is_empty():
		return
	var dt := minf(delta, 0.05)
	_t += dt
	var reduced := UiTokens.reduced_motion()

	if phase == Phase.UNSTABLE:
		if not reduced:
			# Subtle local roof micro-tremor only — never shakes camera or neighbors.
			var amp := 0.0
			if urgency > 0.75:
				amp = lerpf(1.3, 2.7, (urgency - 0.75) / 0.25)
			elif urgency > 0.35:
				amp = lerpf(0.35, 1.3, (urgency - 0.35) / 0.40)
			_shake_offset = Vector2(sin(_t * 58.0) * amp, cos(_t * 47.0) * amp * 0.55)
			if is_instance_valid(_roof) and _has_base:
				_roof.position = _base_pos + _shake_offset

			# Periodic tumbling edge chips + stone dust as urgency mounts.
			var spawn_interval := lerpf(0.36, 0.075, urgency)
			_chip_accum += dt
			if _chip_accum >= spawn_interval:
				_chip_accum = 0.0
				_spawn_edge_chips(1 if urgency < 0.72 else 2, lerpf(0.75, 1.25, urgency))
		else:
			_shake_offset = Vector2.ZERO
			if is_instance_valid(_roof) and _has_base:
				_roof.position = _base_pos

	elif phase == Phase.COLLAPSING:
		_collapse_t += dt
		var k := clampf(_collapse_t / COLLAPSE_DURATION, 0.0, 1.0)
		var drop := (k * k) * (44.0 if reduced else 148.0)
		if is_instance_valid(_roof) and _has_base:
			_roof.position = _base_pos + Vector2(0.0, drop)
			_roof.modulate = Color(0.84, 0.78, 0.78, clampf(1.0 - k * 1.18, 0.0, 1.0))
		if k >= 1.0:
			phase = Phase.GONE
			if is_instance_valid(_roof):
				_roof.visible = false

	# Advance falling masonry chips & dust puffs.
	for i in range(_chips.size() - 1, -1, -1):
		var c := _chips[i]
		c.life = float(c.life) + dt
		if float(c.life) >= float(c.max_life):
			_chips.remove_at(i)
			continue
		var v: Vector2 = c.vel
		v.y += (45.0 if bool(c.dust) else 320.0) * dt
		c.vel = v
		c.pos = (c.pos as Vector2) + v * dt
		_chips[i] = c

	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_roof) or _roof.def == null or phase == Phase.GONE:
		return
	var hw := _roof.def.width * 0.5
	var hd := _roof.def.depth * 0.5
	var top_poly := PackedVector2Array([
		Iso.project(Vector2(-hw, -hd)),
		Iso.project(Vector2(hw, -hd)),
		Iso.project(Vector2(hw, hd)),
		Iso.project(Vector2(-hw, hd)),
	])
	var rim_loop := PackedVector2Array([top_poly[0], top_poly[1], top_poly[2], top_poly[3], top_poly[0]])

	# Safe roof calm rim cue (subtle warm alabaster border during calm start or revive grace).
	if phase == Phase.SAFE:
		if grace_remaining > 0.0:
			draw_polyline(rim_loop, Color(0.62, 0.92, 0.78, 0.55), 2.4, true)
		return

	# Subtle warm-to-crimson surface tension tint on unstable roof (keeps tile art legible).
	var stage := EscapeRules.warning_stage(urgency)
	var rim_col := Color("f3be6d").lerp(Color("e85d4a"), clampf((urgency - 0.30) / 0.70, 0.0, 1.0))
	var pulse := 1.0 if UiTokens.reduced_motion() else (0.76 + 0.24 * sin(_t * lerpf(5.5, 19.0, urgency)))
	draw_colored_polygon(top_poly, Color(rim_col.r, rim_col.g, rim_col.b, 0.08 + 0.19 * urgency * urgency))
	draw_polyline(rim_loop, Color(rim_col.r, rim_col.g, rim_col.b, (0.45 + 0.52 * urgency) * pulse), 2.5 + 2.1 * urgency, true)

	# Progressive fracture cracks radiating inward along tile seams.
	var crack_count := clampi(1 + int(floor(urgency * float(_cracks.size()))), 1, _cracks.size())
	var crack_dark := Color(0.10, 0.06, 0.08, 0.55 + 0.43 * urgency)
	var crack_glow := Color(rim_col.r, rim_col.g, rim_col.b, 0.40 + 0.54 * urgency)
	for ci in crack_count:
		var pts := _cracks[ci]
		var seg_progress := clampf(urgency * 1.45 - float(ci) * 0.14, 0.25, 1.0)
		var max_segs := maxi(1, int(ceil(seg_progress * float(pts.size() - 1))))
		var slice := pts.slice(0, mini(pts.size(), max_segs + 1))
		if slice.size() >= 2:
			if stage >= 1:
				draw_polyline(slice, crack_glow, 4.0 + 1.5 * urgency, true)
			draw_polyline(slice, crack_dark, 2.0 + 1.4 * urgency, true)

	# Diegetic low-profile perimeter fuse arc under reduced motion (or imminent stage)
	# so timing stays readable even muted and without shake.
	if UiTokens.reduced_motion() or stage >= 1:
		var remain := clampf(1.0 - urgency, 0.0, 1.0)
		var center_px := Iso.project(_roof.geometry.landing_center - _roof.geometry.center) if _roof.geometry != null else Vector2.ZERO
		if remain > 0.01:
			var r_px := 36.0
			var arc_pts := PackedVector2Array()
			var steps := maxi(3, int(ceil(remain * 24.0)))
			for si in range(steps + 1):
				var ang := -PI * 0.5 + TAU * remain * (float(si) / float(steps))
				arc_pts.append(center_px + Vector2(cos(ang) * r_px, sin(ang) * r_px * 0.54))
			draw_polyline(arc_pts, Color(rim_col.r, rim_col.g, rim_col.b, 0.55 if not UiTokens.reduced_motion() else 0.85), 2.4, true)

	# Falling terracotta/stone edge chips and dust clouds.
	for c: Dictionary in _chips:
		var life_k := clampf(float(c.life) / float(c.max_life), 0.0, 1.0)
		var a := (1.0 - life_k) * (0.48 if bool(c.dust) else 0.92)
		var p: Vector2 = c.pos
		var sz := float(c.size) * (1.0 + life_k * 0.65 if bool(c.dust) else 1.0 - life_k * 0.25)
		var col: Color = c.col
		if bool(c.dust):
			draw_circle(p, sz, Color(0.84, 0.78, 0.74, a))
		else:
			var chip := PackedVector2Array([
				p + Vector2(-sz, -sz * 0.4),
				p + Vector2(sz * 0.8, -sz * 0.6),
				p + Vector2(sz * 0.6, sz * 0.7),
				p + Vector2(-sz * 0.7, sz * 0.5),
			])
			draw_colored_polygon(chip, Color(col.r, col.g, col.b, a))
