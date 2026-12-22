class_name PostcardView
extends Control
## A collectible postcard with two faces, driven by a PostcardDef.
##
## Front: the picture (the dedicated illustration when the postcard has one,
## otherwise a dusk vista composed from the city's painted skyline art with
## the player's cat on a rooftop ridge), vintage "Greetings from" lettering,
## a perforated stamp and a postmark. Back: the handwritten letter, the
## address lines, the stamp and the cancellation. [method flip] turns it over.
## A sealed postcard (not collected yet) is a closed envelope.

signal flipped(back: bool)

var def: PostcardDef
var sealed := false:
	set(v):
		sealed = v
		_sync()
var show_back := false

var _front: Control
var _front_ink: Control
var _back: Control
var _letter: Label
var _from: Label
var _address: Label
var _flip := 0.0
var _flip_target := 0.0
var _cat: Texture2D
var _far: Texture2D
var _near: Texture2D

const BORDER := 14.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front = Control.new()
	_front.name = "Picture"
	_front.clip_contents = true
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_picture)
	add_child(_front)
	_front_ink = Control.new()
	_front_ink.name = "Lettering"
	_front_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front_ink.draw.connect(_draw_lettering)
	add_child(_front_ink)
	_back = Control.new()
	_back.name = "Back"
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	add_child(_back)
	_letter = Typo.label("", Typo.hand(500.0), 27, JourneyArt.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_letter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_back.add_child(_letter)
	_from = Typo.label("", Typo.hand(600.0), 27, JourneyArt.INK_RED, HORIZONTAL_ALIGNMENT_LEFT)
	_back.add_child(_from)
	_address = Typo.label("", Typo.hand(500.0), 25, JourneyArt.INK_BLUE, HORIZONTAL_ALIGNMENT_LEFT)
	_address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_back.add_child(_address)
	resized.connect(_layout)
	_layout()
	_sync()


func set_postcard(p_def: PostcardDef) -> void:
	def = p_def
	if def != null and def.illustration == null:
		_far = load("res://assets/art/skylines/%s_far.png" % def.city) as Texture2D
		_near = load("res://assets/art/skylines/%s_near.png" % def.city) as Texture2D
	refresh()


## Re-reads texts and the player's cat (costume can change between views).
func refresh() -> void:
	_cat = JourneyArt.cat_pose(Collection.selected("cat"), "idle")
	if def != null:
		_letter.text = Loc.t(def.letter_key)
		_from.text = Loc.t(def.from_key)
		_address.text = Loc.t("postcard.address")
	_sync()


func flip() -> void:
	if sealed:
		return
	show_back = not show_back
	_flip_target = 1.0 if show_back else 0.0
	flipped.emit(show_back)


## Shows a face at once (no animation).
func set_face(back: bool) -> void:
	show_back = back
	_flip = 1.0 if back else 0.0
	_flip_target = _flip
	_sync()


func _process(delta: float) -> void:
	if absf(_flip - _flip_target) > 0.001:
		_flip = move_toward(_flip, _flip_target, delta * 2.6)
		_sync()


func _sync() -> void:
	if _front == null:
		return
	# Half way through the turn the visible face swaps.
	var back_face := _flip >= 0.5
	var turn := absf(cos(_flip * PI))
	pivot_offset = size * 0.5
	scale = Vector2(maxf(turn, 0.02), 1.0 + 0.04 * (1.0 - turn))
	_front.visible = not sealed and not back_face
	_front_ink.visible = not sealed and not back_face
	_back.visible = not sealed and back_face
	queue_redraw()
	_front.queue_redraw()
	_front_ink.queue_redraw()
	_back.queue_redraw()


func _layout() -> void:
	if _front == null:
		return
	var inner := Rect2(Vector2(BORDER, BORDER), size - Vector2(BORDER, BORDER) * 2.0)
	_front.position = inner.position
	_front.size = inner.size
	_front_ink.position = Vector2.ZERO
	_front_ink.size = size
	_back.position = Vector2.ZERO
	_back.size = size
	var split := size.x * 0.58
	var s := clampf(size.x / 620.0, 0.6, 1.4)
	for l: Label in [_letter, _from, _address]:
		l.add_theme_font_size_override("font_size", int((25.0 if l == _address else 27.0) * s))
	_letter.position = Vector2(30.0 * s, 30.0 * s)
	_letter.size = Vector2(split - 52.0 * s, size.y - 110.0 * s)
	_from.position = Vector2(30.0 * s, size.y - 76.0 * s)
	_from.size = Vector2(split - 40.0 * s, 40.0 * s)
	_address.position = Vector2(split + 24.0 * s, size.y * 0.46)
	_address.size = Vector2(size.x - split - 44.0 * s, size.y * 0.4)
	pivot_offset = size * 0.5
	queue_redraw()


# ---------------------------------------------------------------------------
# Card body
# ---------------------------------------------------------------------------
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiDraw.soft_shadow(self, r.grow(-3.0), 8, Pal.with_alpha(Pal.DEEP_NAVY, 0.55), 14.0, 3)
	UiDraw.round_rect(self, r, 8, JourneyArt.PAPER)
	UiDraw.round_rect(self, r.grow(-1.0), 8, Color(0, 0, 0, 0), Pal.with_alpha(JourneyArt.PAPER_EDGE, 0.9), 2)
	if sealed:
		_draw_envelope(r.grow(-BORDER))


func _draw_envelope(inner: Rect2) -> void:
	UiDraw.round_rect(self, inner, 5, JourneyArt.PAPER_SHADE)
	var c := inner.get_center()
	var w := minf(inner.size.x * 0.36, 150.0)
	var h := w * 0.64
	var env := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	UiDraw.round_rect(self, env, 4, JourneyArt.PAPER, Pal.with_alpha(JourneyArt.PENCIL, 0.9), 2)
	draw_polyline(PackedVector2Array([env.position, c + Vector2(0, h * 0.1), Vector2(env.end.x, env.position.y)]), Pal.with_alpha(JourneyArt.PENCIL, 0.9), 2.0, true)
	draw_circle(c + Vector2(0, h * 0.1), 9.0, JourneyArt.INK_RED)
	UiDraw.paw(self, c + Vector2(0, h * 0.1), 6.0, Pal.with_alpha(JourneyArt.PAPER, 0.9))


# ---------------------------------------------------------------------------
# Front: picture
# ---------------------------------------------------------------------------
func _draw_picture() -> void:
	var s := _front.size
	if def == null or s.x < 8.0:
		return
	if def.illustration != null:
		var tex := def.illustration
		var k := maxf(s.x / float(tex.get_width()), s.y / float(tex.get_height()))
		var ts := Vector2(tex.get_width(), tex.get_height()) * k
		_front.draw_texture_rect(tex, Rect2((s - ts) * 0.5, ts), false)
		return
	var horizon := s.y * 0.7
	# Evening sky in soft bands.
	var bands := 18
	for i in bands:
		var t0 := float(i) / float(bands)
		var t1 := float(i + 1) / float(bands)
		var c0 := def.sky_top.lerp(def.sky_horizon, pow(t0, 1.6))
		var c1 := def.sky_top.lerp(def.sky_horizon, pow(t1, 1.6))
		_front.draw_polygon(PackedVector2Array([Vector2(0, t0 * horizon), Vector2(s.x, t0 * horizon), Vector2(s.x, t1 * horizon + 1.0), Vector2(0, t1 * horizon + 1.0)]), PackedColorArray([c0, c0, c1, c1]))
	_front.draw_rect(Rect2(0, horizon, s.x, s.y - horizon), def.sky_horizon)
	# A few stars and the crescent moon.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 26:
		var p := Vector2(rng.randf() * s.x, pow(rng.randf(), 1.4) * horizon * 0.62)
		_front.draw_circle(p, rng.randf_range(0.8, 1.8), Pal.with_alpha(Pal.CREAM, rng.randf_range(0.35, 0.8)))
	if def.moon:
		var mc := Vector2(s.x * 0.52, s.y * 0.12)
		var mr := s.y * 0.05
		for i in 5:
			_front.draw_circle(mc, mr * (4.0 - float(i) * 0.6), Pal.with_alpha(Pal.CREAM, 0.03))
		_front.draw_circle(mc, mr, Pal.CREAM)
		_front.draw_circle(mc + Vector2(mr * 0.45, -mr * 0.2), mr * 0.86, def.sky_top.lerp(def.sky_horizon, pow(mc.y / horizon, 1.6)))
	# Warm glow along the valley.
	for i in 6:
		var k := float(i) / 5.0
		_front.draw_circle(Vector2(s.x * 0.62, horizon), lerpf(s.x * 0.7, s.x * 0.15, k), Pal.with_alpha(Pal.AMBER, 0.035))
	# Painted skyline: far mountains, then the city.
	if _far != null:
		var fw := s.x * 1.5
		var fh := fw * float(_far.get_height()) / float(_far.get_width())
		_front.draw_texture_rect(_far, Rect2(-s.x * 0.18, horizon - fh * 0.86, fw, fh), false, Color(0.82, 0.74, 0.92, 0.95))
	if _near != null:
		var nw := s.x * 1.75
		var nh := nw * float(_near.get_height()) / float(_near.get_width())
		_front.draw_texture_rect(_near, Rect2(-s.x * 0.42, horizon - nh * 0.78 + s.y * 0.06, nw, nh), false, Color(0.62, 0.6, 0.78, 1.0))
	# Foreground roof ridge with tiles, a chimney and the cat on top.
	var ridge_y := s.y * 0.8
	var roof := PackedVector2Array([Vector2(s.x * 0.36, s.y + 4.0), Vector2(s.x * 0.5, ridge_y), Vector2(s.x * 1.02, ridge_y - s.y * 0.02), Vector2(s.x * 1.02, s.y + 4.0)])
	_front.draw_colored_polygon(roof, Pal.mix(Pal.TERRACOTTA, Pal.MIDNIGHT, 0.32))
	for k in 6:
		var t := float(k + 1) / 7.0
		var a := Vector2(lerpf(s.x * 0.5, s.x * 0.36, t), lerpf(ridge_y, s.y, t))
		var b := Vector2(s.x * 1.02, lerpf(ridge_y - s.y * 0.02, s.y, t))
		_front.draw_line(a, b, Pal.with_alpha(Pal.mix(Pal.TERRACOTTA, Pal.MIDNIGHT, 0.55), 0.8), 1.5, true)
	# Scalloped tile courses catching the last light.
	for k in 6:
		var t := (float(k) + 0.5) / 7.0
		var y0 := lerpf(ridge_y, s.y, t)
		var x0 := lerpf(s.x * 0.5, s.x * 0.36, t)
		var step := s.x * 0.045
		var x := x0 + step * 0.5
		while x < s.x:
			_front.draw_arc(Vector2(x, y0 - (x - x0) * 0.04 * (1.0 - t)), step * 0.48, 0.2, PI - 0.2, 8, Pal.with_alpha(Pal.TILE_LIGHT, 0.32 * (1.0 - t * 0.6)), 1.5, true)
			x += step
	_front.draw_line(Vector2(s.x * 0.5, ridge_y), Vector2(s.x * 1.02, ridge_y - s.y * 0.02), Pal.with_alpha(Pal.TILE_LIGHT, 0.9), 3.0, true)
	var chim := Rect2(s.x * 0.86, ridge_y - s.y * 0.11, s.x * 0.05, s.y * 0.11)
	_front.draw_rect(chim, Pal.mix(Pal.STONE_DARK, Pal.MIDNIGHT, 0.35))
	_front.draw_rect(Rect2(chim.position.x - 3.0, chim.position.y - 4.0, chim.size.x + 6.0, 5.0), Pal.mix(Pal.STONE_DARK, Pal.MIDNIGHT, 0.2))
	if _cat != null:
		var ch := s.y * 0.36
		var cw := ch * float(_cat.get_width()) / float(_cat.get_height())
		var foot := Vector2(s.x * 0.66, ridge_y - s.y * 0.008)
		_front.draw_texture_rect(_cat, Rect2(foot.x - cw * 0.5, foot.y - ch * 0.97, cw, ch), false, Color(0.92, 0.88, 0.9, 1.0))


# ---------------------------------------------------------------------------
# Front: lettering, stamp and postmark
# ---------------------------------------------------------------------------
func _draw_lettering() -> void:
	if def == null:
		return
	var s := size
	var k := clampf(s.x / 620.0, 0.6, 1.4)
	var hand := Typo.hand(600.0)
	var greet := Loc.t(def.greeting_key)
	var gp := Vector2(BORDER + 26.0 * k, BORDER + 52.0 * k)
	_front_ink.draw_string_outline(hand, gp, greet, HORIZONTAL_ALIGNMENT_LEFT, -1, int(36 * k), 6, Pal.with_alpha(Pal.DEEP_NAVY, 0.45))
	_front_ink.draw_string(hand, gp, greet, HORIZONTAL_ALIGNMENT_LEFT, -1, int(36 * k), Pal.CREAM)
	var big := Typo.display(820.0, 144.0, 10.0, 1.0)
	var word := Loc.t(def.city_key)
	var fs := int(78 * k)
	var bp := Vector2(BORDER + 24.0 * k, BORDER + 132.0 * k)
	_front_ink.draw_string(big, bp + Vector2(4, 5) * k, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.with_alpha(def.stamp_color.darkened(0.25), 0.95))
	_front_ink.draw_string_outline(big, bp, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(5 * k), Pal.with_alpha(Pal.DEEP_NAVY, 0.6))
	_front_ink.draw_string(big, bp, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.CREAM)
	var stamp := Rect2(s.x - BORDER - 96.0 * k, BORDER + 16.0 * k, 78.0 * k, 92.0 * k)
	_draw_stamp(_front_ink, stamp, k)
	_draw_postmark(_front_ink, stamp.position + Vector2(-18.0 * k, stamp.size.y * 0.74), k, Pal.with_alpha(Pal.CREAM, 0.55))


func _draw_stamp(ci: CanvasItem, r: Rect2, k: float) -> void:
	var paper := JourneyArt.PAPER
	ci.draw_rect(r.grow(5.0 * k), paper)
	var dots := 8
	for i in dots:
		var t := (float(i) + 0.5) / float(dots)
		for p: Vector2 in [Vector2(r.position.x + r.size.x * t, r.position.y - 5.0 * k), Vector2(r.position.x + r.size.x * t, r.end.y + 5.0 * k)]:
			ci.draw_circle(p, 2.4 * k, Pal.with_alpha(Pal.DEEP_NAVY, 0.55))
		var ty := r.position.y + r.size.y * t
		for p: Vector2 in [Vector2(r.position.x - 5.0 * k, ty), Vector2(r.end.x + 5.0 * k, ty)]:
			ci.draw_circle(p, 2.4 * k, Pal.with_alpha(Pal.DEEP_NAVY, 0.55))
	ci.draw_rect(r, def.stamp_color)
	ci.draw_rect(r.grow(-4.0 * k), Pal.with_alpha(paper, 0.7), false, 1.5)
	var c := r.get_center() + Vector2(0, 8.0 * k)
	var ink := Pal.with_alpha(paper, 0.92)
	match def.stamp_motif:
		PostcardDef.Motif.SEBILJ:
			ci.draw_rect(Rect2(c.x - 14.0 * k, c.y - 12.0 * k, 28.0 * k, 22.0 * k), ink)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-21, -12) * k, c + Vector2(21, -12) * k, c + Vector2(15, -17) * k, c + Vector2(-15, -17) * k]), ink)
			var dome := PackedVector2Array()
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				dome.append(c + Vector2(cos(a) * 15.0, -17.0 + sin(a) * 14.0) * k)
			ci.draw_colored_polygon(dome, ink)
			ci.draw_line(c + Vector2(0, -31) * k, c + Vector2(0, -38) * k, ink, 2.0 * k, true)
			for x: float in [-7.0, 0.0, 7.0]:
				ci.draw_rect(Rect2(c.x + (x - 2.0) * k, c.y - 8.0 * k, 4.0 * k, 12.0 * k), def.stamp_color)
		PostcardDef.Motif.DOME:
			ci.draw_rect(Rect2(c.x - 19.0 * k, c.y - 4.0 * k, 38.0 * k, 16.0 * k), ink)
			var dome := PackedVector2Array()
			for i in 15:
				var a := PI + PI * float(i) / 14.0
				dome.append(c + Vector2(cos(a) * 20.0, -4.0 + sin(a) * 20.0) * k)
			ci.draw_colored_polygon(dome, ink)
			ci.draw_line(c + Vector2(0, -24) * k, c + Vector2(0, -36) * k, ink, 2.4 * k, true)
			ci.draw_circle(c + Vector2(0, -37.5) * k, 2.8 * k, ink)
			for x: float in [-11.0, 0.0, 11.0]:
				ci.draw_rect(Rect2(c.x + (x - 2.5) * k, c.y - 1.0 * k, 5.0 * k, 9.0 * k), def.stamp_color)
		PostcardDef.Motif.TOWER:
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -38) * k, c + Vector2(5, -12) * k, c + Vector2(-5, -12) * k,
			]), ink)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(5, -12) * k, c + Vector2(10, 1) * k, c + Vector2(-10, 1) * k, c + Vector2(-5, -12) * k,
			]), ink)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-10, 1) * k, c + Vector2(-6, 1) * k, c + Vector2(-10, 13) * k, c + Vector2(-18, 13) * k,
			]), ink)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(6, 1) * k, c + Vector2(10, 1) * k, c + Vector2(18, 13) * k, c + Vector2(10, 13) * k,
			]), ink)
			ci.draw_rect(Rect2(c.x - 13.0 * k, c.y + 1.0 * k, 26.0 * k, 2.6 * k), ink)
			ci.draw_rect(Rect2(c.x - 7.5 * k, c.y - 8.0 * k, 15.0 * k, 2.4 * k), ink)
			ci.draw_circle(c + Vector2(0, -39.5) * k, 2.4 * k, ink)
		_:
			ci.draw_rect(Rect2(c.x - 3.0 * k, c.y - 34.0 * k, 6.0 * k, 44.0 * k), ink)
	var vf := Typo.ui_semibold()
	ci.draw_string(vf, r.position + Vector2(6.0, 18.0) * k, def.stamp_value, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), ink)


func _draw_postmark(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	ci.draw_arc(c, 30.0 * k, 0.0, TAU, 40, col, 2.0 * k, true)
	ci.draw_arc(c, 24.0 * k, 0.0, TAU, 40, col, 1.2 * k, true)
	var f := Typo.ui_semibold()
	var t := "KROVOVI"
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * k)).x
	ci.draw_string(f, c + Vector2(-tw * 0.5, 4.0 * k), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * k), col)
	for i in 3:
		var y := c.y + (float(i) - 1.0) * 9.0 * k
		var pts := PackedVector2Array()
		for j in 13:
			var x := c.x + 30.0 * k + float(j) * 6.0 * k
			pts.append(Vector2(x, y + sin(float(j) * 1.4) * 2.5 * k))
		ci.draw_polyline(pts, col, 1.5 * k, true)


# ---------------------------------------------------------------------------
# Back: letter side
# ---------------------------------------------------------------------------
func _draw_back() -> void:
	if def == null:
		return
	var s := size
	var k := clampf(s.x / 620.0, 0.6, 1.4)
	var split := s.x * 0.58
	_back.draw_line(Vector2(split, 28.0 * k), Vector2(split, s.y - 28.0 * k), Pal.with_alpha(JourneyArt.PENCIL, 0.7), 1.5, true)
	for i in 3:
		var y := s.y * 0.56 + float(i) * 44.0 * k
		_back.draw_line(Vector2(split + 24.0 * k, y), Vector2(s.x - 26.0 * k, y), Pal.with_alpha(JourneyArt.PENCIL, 0.6), 1.2, true)
	var stamp := Rect2(s.x - 26.0 * k - 78.0 * k, 26.0 * k, 78.0 * k, 92.0 * k)
	_draw_stamp(_back, stamp, k)
	_draw_postmark(_back, stamp.position + Vector2(-24.0 * k, stamp.size.y * 0.7), k, Pal.with_alpha(JourneyArt.INK, 0.5))
	var pm := Loc.t(def.postmark_key)
	var f := Typo.ui_semibold()
	_back.draw_string(f, Vector2(split + 24.0 * k, stamp.end.y + 30.0 * k), pm, HORIZONTAL_ALIGNMENT_LEFT, s.x - split - 50.0 * k, int(13 * k), Pal.with_alpha(JourneyArt.INK_SOFT, 0.8))
	var foot := "KROVOVI · " + Loc.t(def.title_key)
	_back.draw_string(f, Vector2(30.0 * k, s.y - 20.0 * k), foot.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, split - 40.0 * k, int(11 * k), Pal.with_alpha(JourneyArt.INK_SOFT, 0.55))
