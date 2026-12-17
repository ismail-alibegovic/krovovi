class_name FeedbackFx
extends Node2D
## Lightweight world-space feedback: landing dust, perfect sparkle bursts,
## teeter pebbles and floating score popups. Purely cosmetic.

enum Kind { DUST, SPARK, RING, STAR, CONFETTI }

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var col: Color
	var kind: int
	var gravity: float = 0.0
	var drag: float = 1.0
	var grow: float = 0.0
	var rot: float = 0.0
	var spin: float = 0.0

class FloatText:
	var pos: Vector2
	var text: String
	var col: Color
	var life: float
	var max_life: float
	var size: int
	var delay: float
	var outline: bool

var _parts: Array[Particle] = []
var _popups: Array[FloatText] = []
var _rng := RandomNumberGenerator.new()
var _font: Font
var _dirty: bool = false


func _ready() -> void:
	_rng.seed = 90210
	_font = Typo.ui_semibold()


func _process(delta: float) -> void:
	if _parts.is_empty() and _popups.is_empty():
		if _dirty:
			_dirty = false
			queue_redraw()
		return
	for p in _parts:
		p.life += delta
		p.vel.y += p.gravity * delta
		p.vel *= pow(p.drag, delta * 60.0)
		p.pos += p.vel * delta
		p.rot += p.spin * delta
	_parts = _parts.filter(func(p: Particle) -> bool: return p.life < p.max_life)
	for pop in _popups:
		if pop.delay > 0.0:
			pop.delay -= delta
		else:
			pop.life += delta
	_popups = _popups.filter(func(p: FloatText) -> bool: return p.life < p.max_life or p.delay > 0.0)
	_dirty = true
	queue_redraw()


func clear() -> void:
	_parts.clear()
	_popups.clear()
	_dirty = true
	queue_redraw()


func has_active() -> bool:
	return not _parts.is_empty() or not _popups.is_empty()


# ---------------------------------------------------------------------------
# Effects
# ---------------------------------------------------------------------------
func dust(pos: Vector2, strength: float = 1.0) -> void:
	for i in int(7 * strength):
		var p := Particle.new()
		p.kind = Kind.DUST
		p.pos = pos + Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-4.0, 2.0))
		var ang := _rng.randf_range(-PI, 0.0)
		p.vel = Vector2(cos(ang), sin(ang) * 0.5) * _rng.randf_range(24.0, 64.0) * strength + Vector2(0, -12.0)
		p.max_life = _rng.randf_range(0.32, 0.52)
		p.life = 0.0
		p.size = _rng.randf_range(4.5, 8.5)
		p.grow = 16.0
		p.drag = 0.93
		p.gravity = -24.0
		p.col = Pal.mix(Pal.CREAM, Pal.LAVENDER, 0.45)
		_parts.append(p)


func perfect(pos: Vector2) -> void:
	# Expanding ring.
	var ring := Particle.new()
	ring.kind = Kind.RING
	ring.pos = pos + Vector2(0, 2)
	ring.vel = Vector2.ZERO
	ring.max_life = 0.5
	ring.life = 0.0
	ring.size = 14.0
	ring.grow = 170.0
	ring.col = Pal.AMBER
	_parts.append(ring)
	# Second, delayed-looking thin ring (slower, lighter).
	var ring2 := Particle.new()
	ring2.kind = Kind.RING
	ring2.pos = ring.pos
	ring2.vel = Vector2.ZERO
	ring2.life = 0.0
	ring2.size = ring.size
	ring2.max_life = 0.72
	ring2.grow = 110.0
	ring2.col = Pal.CREAM
	_parts.append(ring2)
	# Sparks.
	for i in 16:
		var p := Particle.new()
		p.kind = Kind.SPARK
		p.pos = pos + Vector2(0, -6)
		var ang := TAU * float(i) / 16.0 + _rng.randf_range(-0.2, 0.2)
		var speed := _rng.randf_range(120.0, 280.0)
		p.vel = Vector2(cos(ang), sin(ang) * 0.72) * speed + Vector2(0, -60.0)
		p.max_life = _rng.randf_range(0.45, 0.8)
		p.life = 0.0
		p.size = _rng.randf_range(2.0, 3.6)
		p.gravity = 430.0
		p.drag = 0.95
		p.col = Pal.AMBER if i % 3 != 0 else Pal.CREAM
		_parts.append(p)
	# Sparkle stars drifting up.
	for i in 7:
		var s := Particle.new()
		s.kind = Kind.STAR
		s.pos = pos + Vector2(_rng.randf_range(-46.0, 46.0), _rng.randf_range(-58.0, 6.0))
		s.vel = Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-58.0, -26.0))
		s.max_life = _rng.randf_range(0.5, 0.85)
		s.life = 0.0
		s.size = _rng.randf_range(6.0, 11.0)
		s.drag = 0.96
		s.spin = _rng.randf_range(-4.0, 4.0)
		s.col = Pal.CREAM if i % 2 == 0 else Pal.AMBER
		_parts.append(s)


func bonus_confetti(pos: Vector2) -> void:
	for i in 14:
		var p := Particle.new()
		p.kind = Kind.CONFETTI
		p.pos = pos + Vector2(0, -10)
		var ang := _rng.randf_range(-PI * 0.92, -PI * 0.08)
		p.vel = Vector2(cos(ang), sin(ang)) * _rng.randf_range(120.0, 260.0)
		p.max_life = _rng.randf_range(0.6, 1.0)
		p.life = 0.0
		p.size = _rng.randf_range(4.0, 7.0)
		p.gravity = 420.0
		p.drag = 0.97
		p.spin = _rng.randf_range(-9.0, 9.0)
		p.rot = _rng.randf_range(0.0, TAU)
		p.col = [Pal.AMBER, Pal.CREAM, Pal.TERRACOTTA, Pal.AMBER][i % 4]
		_parts.append(p)


func teeter(pos: Vector2) -> void:
	for i in 4:
		var p := Particle.new()
		p.kind = Kind.DUST
		p.pos = pos + Vector2(_rng.randf_range(-10.0, 10.0), 0)
		p.vel = Vector2(_rng.randf_range(-20.0, 20.0), _rng.randf_range(-20.0, -6.0))
		p.max_life = _rng.randf_range(0.25, 0.4)
		p.life = 0.0
		p.size = _rng.randf_range(3.0, 5.0)
		p.col = Pal.mix(Pal.LAVENDER, Pal.CREAM, 0.3)
		p.drag = 0.92
		_parts.append(p)


func popup(text: String, pos: Vector2, col: Color, size: int = 30, delay: float = 0.0) -> void:
	var pop := FloatText.new()
	pop.text = text
	pop.pos = pos
	pop.col = col
	pop.size = size
	pop.max_life = 0.95
	pop.life = 0.0
	pop.delay = delay
	pop.outline = true
	_popups.append(pop)


# ---------------------------------------------------------------------------
# Draw
# ---------------------------------------------------------------------------
func _draw() -> void:
	for p in _parts:
		var k := clampf(p.life / p.max_life, 0.0, 1.0)
		match p.kind:
			Kind.DUST:
				var r := p.size + p.grow * k
				draw_circle(p.pos, r, Pal.with_alpha(p.col, 0.34 * (1.0 - k) * (1.0 - k)))
			Kind.SPARK:
				var a := 1.0 - k * k
				var tail := p.pos - p.vel * 0.035
				draw_line(tail, p.pos, Pal.with_alpha(p.col, a), p.size * (1.0 - 0.4 * k), true)
				draw_circle(p.pos, p.size * 0.62 * (1.0 - 0.5 * k), Pal.with_alpha(Pal.CREAM, a))
			Kind.RING:
				var radius := p.size + p.grow * (1.0 - pow(1.0 - k, 2.2))
				var ca := (1.0 - k)
				draw_arc(p.pos, radius, 0.0, TAU, 36, Pal.with_alpha(p.col, 0.75 * ca * ca), 3.5 * ca + 0.6, true)
			Kind.STAR:
				var sa := sin(clampf(k, 0.0, 1.0) * PI)
				_draw_sparkle(p.pos, p.size * (0.5 + 0.6 * sa), p.rot, Pal.with_alpha(p.col, sa))
			Kind.CONFETTI:
				var ca2 := 1.0 - pow(k, 3.0)
				var c := cos(p.rot)
				var s := sin(p.rot)
				var hx := p.size
				var hy := p.size * 0.45 * (0.4 + 0.6 * absf(sin(p.rot * 1.7)))
				var pts := PackedVector2Array([
					p.pos + Vector2(-hx * c + hy * s, -hx * s - hy * c),
					p.pos + Vector2(hx * c + hy * s, hx * s - hy * c),
					p.pos + Vector2(hx * c - hy * s, hx * s + hy * c),
					p.pos + Vector2(-hx * c - hy * s, -hx * s + hy * c)])
				draw_colored_polygon(pts, Pal.with_alpha(p.col, ca2))
	for pop in _popups:
		if pop.delay > 0.0:
			continue
		var k2 := clampf(pop.life / pop.max_life, 0.0, 1.0)
		# Pop-in scale with a light overshoot, then fade.
		var scale_in := 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.18, k2)) + 0.0
		var alpha := 1.0 - smoothstep(0.62, 1.0, k2)
		alpha *= smoothstep(0.0, 0.08, k2)
		var rise := 46.0 * (1.0 - pow(1.0 - k2, 2.0))
		var size := int(round(pop.size * (0.7 + 0.3 * minf(1.0, k2 / 0.14)) * scale_in))
		var p_pos: Vector2 = pop.pos + Vector2(0.0, -rise)
		var w := 640.0
		draw_string_outline(_font, Vector2(p_pos.x - w * 0.5, p_pos.y), pop.text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 8, Pal.with_alpha(Pal.DEEP_NAVY, 0.9 * alpha))
		draw_string(_font, Vector2(p_pos.x - w * 0.5, p_pos.y), pop.text, HORIZONTAL_ALIGNMENT_CENTER, w, size, Pal.with_alpha(pop.col, alpha))


func _draw_sparkle(center: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 + rot
		var rr := r if i % 2 == 0 else r * 0.24
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


func translate_origin(shift: Vector2) -> void:
	for particle in _parts:
		particle.pos -= shift
	for popup in _popups:
		popup.pos -= shift
	queue_redraw()
