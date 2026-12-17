class_name WeatherLayer
extends Control
## Screen-space rain or snow drawn above the world and below the HUD.
## Light by design: a fixed pool of particles, no physics, no allocation per
## frame, nothing that touches gameplay. Hidden for dusk and night.

const RAIN := 70
const SNOW := 60

var mode := "dusk"
var _drops: Array[Vector4] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()


func refresh() -> void:
	mode = Atmosphere.current()
	visible = mode == "rain" or mode == "snow"
	set_process(visible)
	_drops.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in (RAIN if mode == "rain" else SNOW):
		# x, y (0..1), speed, size/phase
		_drops.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.7, 1.3), rng.randf()))
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if mode == "rain":
		var col := Color(0.78, 0.84, 1.0, 0.22)
		for d in _drops:
			var y := fposmod(d.y + _t * 1.35 * d.z, 1.1) - 0.05
			var x := fposmod(d.x - y * 0.12, 1.0)
			var p := Vector2(x * w, y * h)
			var len := 26.0 * d.z
			draw_line(p, p + Vector2(-len * 0.22, len), Color(col, col.a * (0.6 + 0.4 * d.w)), 1.4, true)
	elif mode == "snow":
		for d in _drops:
			var y2 := fposmod(d.y + _t * 0.06 * d.z, 1.08) - 0.04
			var x2 := fposmod(d.x + sin(_t * 0.8 + d.w * TAU) * 0.012, 1.0)
			var r := 1.4 + 2.2 * d.w
			draw_circle(Vector2(x2 * w, y2 * h), r, Color(0.96, 0.96, 1.0, 0.55 + 0.3 * d.w))
