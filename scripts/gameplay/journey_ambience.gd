class_name JourneyAmbience
extends Control
## Screen-space living details over a Journey level: slow golden dust in the
## low sun, or a few fireflies over the evening gardens. Drawn above the
## world and below the HUD, never interactive, at most a few dozen circles.

var kind: int = JourneyAtmosphere.Motes.NONE
var count := 0
var _seeds: Array[Vector4] = [] # x, y, speed, phase
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)


func configure(atm: JourneyAtmosphere) -> void:
	kind = atm.motes if atm != null else JourneyAtmosphere.Motes.NONE
	count = atm.mote_count if atm != null else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4117 + count
	_seeds.clear()
	for i in count:
		_seeds.append(Vector4(rng.randf(), rng.randf_range(0.3, 1.0), rng.randf_range(0.6, 1.4), rng.randf() * TAU))
	visible = kind != JourneyAtmosphere.Motes.NONE and count > 0
	set_process(visible)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	for i in _seeds.size():
		var m := _seeds[i]
		match kind:
			JourneyAtmosphere.Motes.DUST:
				# Rising, sideways-drifting specks catching the low sun.
				var y := fposmod(m.y - _t * 0.012 * m.z, 1.0)
				var x := m.x + sin(_t * 0.4 * m.z + m.w) * 0.025
				var a := 0.16 + 0.14 * sin(_t * 1.6 * m.z + m.w)
				var p := Vector2(x * s.x, (0.28 + y * 0.72) * s.y)
				draw_circle(p, 1.4 + m.z * 0.9, Color(1.0, 0.86, 0.55, a))
			JourneyAtmosphere.Motes.FIREFLIES:
				# Wandering points that breathe in and out.
				var p := Vector2(
					(m.x + sin(_t * 0.23 * m.z + m.w) * 0.06) * s.x,
					(0.42 + m.y * 0.55 + cos(_t * 0.31 * m.z + m.w * 1.7) * 0.03) * s.y)
				var breath := maxf(0.0, sin(_t * 0.9 * m.z + m.w))
				if breath > 0.02:
					draw_circle(p, 9.0, Color(1.0, 0.82, 0.45, 0.08 * breath))
					draw_circle(p, 2.2, Color(1.0, 0.93, 0.7, 0.85 * breath))
