extends Node2D
## Decorative far horizon of the active city; parent is the Backdrop.
##
## Two Blender-rendered skyline layers (see tools/art/skylines.py) sit on the
## same horizon band the Sarajevo horizon uses, where the Backdrop's lower
## matte dissolves into the ground plane. Istanbul adds a quiet strip of
## water with drifting light reflections between the two shores. Nothing here
## is interactive or tied to gameplay; textures load the first time the layer
## is shown, so only cities that are actually played cost memory.

# Ground line of the skyline, as a fraction of height: the backdrop's decor
# horizon, where the street floor dissolves into haze over the skyline base.
const BASE_LINE := Backdrop.DECOR_HORIZON
const GROUND_IN_TEXTURE := 0.925 # z = 0 in the render, from the texture top
const WIDTH := 1.16 # skyline width relative to the screen, for gentle parallax

var city := ""
var original: Control
var _far: Texture2D
var _near: Texture2D
var _t := 0.0


func _ready() -> void:
	var p := get_parent()
	if p is Control:
		original = p
		original.resized.connect(queue_redraw)
	set_process(city == "istanbul" and visible)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(city == "istanbul" and visible)
		queue_redraw()


func _ensure_textures() -> void:
	if _far == null:
		_far = load("res://assets/art/skylines/%s_far.png" % city) as Texture2D
	if _near == null:
		_near = load("res://assets/art/skylines/%s_near.png" % city) as Texture2D


func textures_loaded() -> bool:
	return _far != null and _near != null


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _pan() -> Vector2:
	if is_instance_valid(original) and "_pan" in original:
		return original.get("_pan")
	return Vector2.ZERO


func _draw() -> void:
	if not is_instance_valid(original):
		return
	var w: float = original.size.x
	var h: float = original.size.y
	if w < 8 or h < 8:
		return
	_ensure_textures()
	var pan := _pan()
	var tex_w := w * WIDTH
	var tex_h := tex_w * 0.2
	# On very tall/narrow screens keep the skyline from towering over the play
	# field; on wide screens keep it from shrinking into a strip.
	tex_h = clampf(tex_h, h * 0.10, h * 0.165)
	tex_w = tex_h * 5.0
	var base := h * BASE_LINE
	var top := base - tex_h * GROUND_IN_TEXTURE
	var x0 := (w - tex_w) * 0.5
	if _far != null:
		var far_h := tex_h * 0.92
		draw_texture_rect(_far, Rect2(x0 - pan.x * 10.0 + tex_w * 0.04, base - far_h * GROUND_IN_TEXTURE - h * 0.012, tex_w * 0.92, far_h), false)
	if city == "istanbul":
		_draw_water(w, h, base, pan)
	if _near != null:
		draw_texture_rect(_near, Rect2(x0 - pan.x * 22.0, top, tex_w, tex_h), false)


## A thin strip of evening water between the shores, with slow reflections.
func _draw_water(w: float, h: float, base: float, pan: Vector2) -> void:
	var y0 := base - h * 0.018
	var y1 := base + h * 0.022
	var water := Color(0.30, 0.31, 0.44, 0.62)
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
		PackedColorArray([Color(water.lightened(0.12), 0.0), Color(water.lightened(0.12), 0.0), water, water]))
	draw_line(Vector2(0, y0 + h * 0.006), Vector2(w, y0 + h * 0.006), Color(0.86, 0.62, 0.50, 0.16), 1.0, true)
	for i in 26:
		var fx := fposmod(float(i * 97 % 101) / 101.0 + _t * (0.004 + float(i % 3) * 0.0015), 1.0)
		var x := fx * w - pan.x * 16.0
		var y := y0 + h * (0.010 + float(i * 7 % 11) / 11.0 * 0.026)
		var length := 4.0 + float(i % 4) * 3.0
		var a := 0.10 + 0.08 * sin(_t * 1.3 + float(i))
		draw_line(Vector2(x - length * 0.5, y), Vector2(x + length * 0.5, y), Color(0.96, 0.78, 0.49, maxf(a, 0.02)), 1.0, true)
