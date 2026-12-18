class_name CameraRig
extends RefCounted
## Smooth isometric follow camera. Instead of moving a Camera2D it computes a
## pan/zoom transform for the world node so that the current rooftop and the
## next one are always framed inside the play area, above the HUD and above the
## bottom safe area. Landing triggers a set_target() call which glides to the
## new pair; perfect landings add a tiny zoom pulse.

const SIDE_MARGIN := 40.0
const MIN_ZOOM := 0.52
const MAX_ZOOM := 1.14
## Critically damped glide times (s): the camera eases in and out instead of
## starting at full speed the moment it is retargeted.
const FOCUS_TIME := 0.42
const ZOOM_TIME := 0.5
const ARC_HEADROOM := 96.0
const ANCHOR_Y := 0.42

var view_size := Vector2(720.0, 1280.0)
var safe_top := 200.0
var safe_bottom := 130.0

var focus := Vector2.ZERO
var zoom := 1.0

var _target_focus := Vector2.ZERO
var _focus_vel := Vector2.ZERO
var _zoom_vel := 0.0
var _target_zoom := 1.0
var _anchor := Vector2(360.0, 700.0)
var _pulse := 0.0
var _ref_focus := Vector2.ZERO
var _has_ref := false
var _shake_t := 0.0
var _shake_amp := 0.0


func configure(p_view_size: Vector2, p_safe_top: float, p_safe_bottom: float) -> void:
	view_size = p_view_size
	safe_top = p_safe_top
	safe_bottom = p_safe_bottom


## Frames [param roofs] (one or two rooftop geometries). When [param immediate]
## is true the camera snaps there (used when a run starts or restarts).
func set_target(roofs: Array, immediate: bool = false) -> void:
	if roofs.is_empty():
		return
	var frame := _frame(roofs)
	_target_focus = frame["focus"]
	_target_zoom = frame["zoom"]
	_anchor = frame["anchor"]
	if immediate or not _has_ref:
		focus = _target_focus
		zoom = _target_zoom
		_focus_vel = Vector2.ZERO
		_zoom_vel = 0.0
		if not _has_ref:
			_ref_focus = focus
			_has_ref = true


func _frame(roofs: Array) -> Dictionary:
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for entry in roofs:
		var g: RooftopGeometry = entry
		if g == null:
			continue
		var rect := g.def.top_rect_local()
		for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			var p := Iso.project(g.center + corner, g.elevation)
			min_p = Vector2(minf(min_p.x, p.x), minf(min_p.y, p.y))
			max_p = Vector2(maxf(max_p.x, p.x), maxf(max_p.y, p.y))
		# Weight the lower facade so buildings feel grounded in the frame.
		var base := Iso.project(g.center, g.elevation) + Vector2(0.0, g.def.facade_depth * Iso.Z_SCALE * 0.42)
		max_p.y = maxf(max_p.y, base.y)
	# Headroom for the jump arc and the cat's ears.
	min_p.y -= ARC_HEADROOM
	var bbox := Rect2(min_p, max_p - min_p)
	var avail_w := view_size.x - SIDE_MARGIN * 2.0
	var avail_h := maxf(view_size.y - safe_top - safe_bottom, 200.0)
	var z := minf(avail_w / maxf(bbox.size.x, 1.0), avail_h / maxf(bbox.size.y, 1.0))
	z = clampf(z, MIN_ZOOM, MAX_ZOOM)
	# Sit the pair slightly above centre: the facades and streets below fill
	# the lower screen instead of empty sky filling the top.
	var anchor := Vector2(view_size.x * 0.5, safe_top + avail_h * ANCHOR_Y)
	return {"focus": bbox.position + bbox.size * 0.5, "zoom": z, "anchor": anchor}


## True once the camera has (almost) arrived at its target framing.
func is_settled() -> bool:
	return focus.distance_to(_target_focus) < 24.0 and absf(zoom - _target_zoom) < 0.035


func update(delta: float) -> void:
	var fx := _smooth(focus.x, _target_focus.x, _focus_vel.x, FOCUS_TIME, delta)
	var fy := _smooth(focus.y, _target_focus.y, _focus_vel.y, FOCUS_TIME, delta)
	var zz := _smooth(zoom, _target_zoom, _zoom_vel, ZOOM_TIME, delta)
	focus = Vector2(fx.x, fy.x)
	_focus_vel = Vector2(fx.y, fy.y)
	zoom = zz.x
	_zoom_vel = zz.y
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 2.6)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)


## One critically damped step: returns (value, velocity).
static func _smooth(current: float, target: float, vel: float, time: float, delta: float) -> Vector2:
	var omega := 2.0 / maxf(time, 0.001)
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - target
	var temp := (vel + omega * change) * delta
	return Vector2(target + (change + temp) * e, (vel - omega * temp) * e)


## Subtle celebratory zoom pulse on a perfect landing.
func pulse(strength: float = 1.0) -> void:
	_pulse = maxf(_pulse, strength)


## Small downward bump when the cat slips.
func bump(strength: float = 1.0) -> void:
	_shake_t = 0.22
	_shake_amp = 5.0 * strength


func apply(world: Node2D) -> void:
	var pulse_mod := sin(_pulse * PI) * 0.032 * _pulse
	var z := zoom * (1.0 + pulse_mod)
	var offset := _anchor + Vector2(0.0, -3.0 * sin(_pulse * PI) * _pulse)
	if _shake_t > 0.0:
		offset.y += sin(_shake_t / 0.22 * PI * 3.0) * _shake_amp
	world.scale = Vector2(z, z)
	world.position = offset - focus * z


## Current world point shown at the anchor, for HUD-anchored effects.
func world_to_view(world_point: Vector2) -> Vector2:
	var z := zoom
	return _anchor + (world_point - focus) * z


func pan() -> Vector2:
	if not _has_ref:
		return Vector2.ZERO
	var d := focus - _ref_focus
	return Vector2(clampf(d.x / 460.0, -1.0, 1.0), clampf(d.y / 320.0, -1.0, 1.0))


func reset() -> void:
	_has_ref = false
	_pulse = 0.0
	_shake_t = 0.0


## Rebase the world without a visible snap or change in backdrop parallax.
func translate_origin(shift: Vector2) -> void:
	focus -= shift
	_target_focus -= shift
	_ref_focus -= shift
