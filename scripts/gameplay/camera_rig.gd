class_name CameraRig
extends RefCounted
## Smooth isometric follow camera. Instead of moving a Camera2D it computes a
## pan/zoom transform for the world node so that the current rooftop and the
## next one are always framed inside the play area, above the HUD and above the
## bottom safe area. Landing triggers a set_target() call which glides to the
## new pair; perfect landings add a tiny zoom pulse.

const SIDE_MARGIN := 40.0
const MIN_ZOOM := 0.52
const FIT_MARGIN := 28.0
const MAX_ZOOM := 0.88
const FOCUS_RATE := 4.2
const ZOOM_RATE := 3.4
const ARC_HEADROOM := 96.0

var view_size := Vector2(720.0, 1280.0)
var safe_top := 200.0
var safe_bottom := 130.0

var focus := Vector2.ZERO
var zoom := 1.0

var _target_focus := Vector2.ZERO
var _target_zoom := 1.0
var _anchor := Vector2(360.0, 700.0)
var _ref_focus := Vector2.ZERO
var _has_ref := false
var _shake_t := 0.0
var _shake_amp := 0.0
var _pulse_t := 0.0
var _pulse_amp := 0.0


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
	var anchor := Vector2(view_size.x * 0.5, safe_top + avail_h * 0.5)
	return {"focus": bbox.position + bbox.size * 0.5, "zoom": z, "anchor": anchor}


## True once the camera has (almost) arrived at its target framing.
func is_settled() -> bool:
	return focus.distance_to(_target_focus) < 24.0 and absf(zoom - _target_zoom) < 0.035


func update(delta: float) -> void:
	var kf := 1.0 - exp(-FOCUS_RATE * delta)
	var kz := 1.0 - exp(-ZOOM_RATE * delta)
	focus = focus.lerp(_target_focus, kf)
	zoom = lerpf(zoom, _target_zoom, kz)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - delta)


## Safety fit for the actual top surfaces at charge time. Uniform scale and
## translation only; neither the roof mesh nor the gameplay pose is modified.
func ensure_roofs_visible(roofs: Array) -> void:
	if roofs.is_empty():
		return
	var safe := Rect2(Vector2(FIT_MARGIN, safe_top + 6.0),
		Vector2(maxf(10.0, view_size.x - FIT_MARGIN * 2.0), maxf(10.0, view_size.y - safe_top - safe_bottom - 12.0)))
	var bounds := top_bounds(roofs[0])
	for k in range(1, roofs.size()):
		bounds = bounds.merge(top_bounds(roofs[k]))
	zoom = minf(zoom, minf(safe.size.x / maxf(1.0, bounds.size.x), safe.size.y / maxf(1.0, bounds.size.y)))
	var top_left := _anchor + (bounds.position - focus) * zoom
	var shift := Vector2(
		clampf(top_left.x, safe.position.x, maxf(safe.position.x, safe.end.x - bounds.size.x * zoom)) - top_left.x,
		clampf(top_left.y, safe.position.y, maxf(safe.position.y, safe.end.y - bounds.size.y * zoom)) - top_left.y)
	focus -= shift / zoom


static func top_bounds(roof: RooftopGeometry) -> Rect2:
	var r := roof.def.top_rect_local()
	var box := Rect2(Iso.project(roof.center + r.position, roof.elevation), Vector2.ZERO)
	for p in [r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]:
		box = box.expand(Iso.project(roof.center + p, roof.elevation))
	return box


func roof_screen_bounds(roof: RooftopGeometry) -> Rect2:
	var box := top_bounds(roof).grow(38.0)
	box.size.y += roof.def.facade_depth * Iso.Z_SCALE
	return Rect2(world_to_view(box.position), box.size * zoom)


func roof_intersects_view(roof: RooftopGeometry) -> bool:
	return roof_screen_bounds(roof).intersects(Rect2(Vector2.ZERO, view_size).grow(14.0))


## Small downward bump when the cat slips.
func bump(strength: float = 1.0) -> void:
	_shake_t = 0.22
	_shake_amp = 5.0 * strength


## Brief elastic zoom pulse on Perfect and Streak landings.
func pulse(strength: float = 1.0) -> void:
	_pulse_t = 0.28
	_pulse_amp = 0.022 * clampf(strength, 0.5, 2.0)


func apply(world: Node2D) -> void:
	var z := zoom
	if _pulse_t > 0.0:
		var pk := _pulse_t / 0.28
		z *= 1.0 + sin(pk * PI) * _pulse_amp
	var offset := _anchor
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
	_shake_t = 0.0
	_pulse_t = 0.0


## Rebase the world without a visible snap or change in backdrop parallax.
func translate_origin(shift: Vector2) -> void:
	focus -= shift
	_target_focus -= shift
	_ref_focus -= shift
