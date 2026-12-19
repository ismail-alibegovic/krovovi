class_name PostcardArt
extends Control
## A collectible postcard picture painted from the game's own pieces: the
## living dusk Backdrop (sun, clouds, the city's domes and minarets), a
## Sarajevo rooftop with its Mahala façade and the player's cat resting on it,
## framed as a cream paper card with a stamp and postmark. No new assets.

const ROOF := preload("res://resources/rooftops/terracotta_wide.tres")

var postcard_id := "sarajevo_letter"
## Sealed postcards show the paper card with an envelope mark, no picture.
var sealed := false:
	set(v):
		sealed = v
		_sync()

var _window: Control
var _sky: Backdrop
var _roof: Rooftop
var _cat: Cat
var _stamp: Control

const BORDER := 12.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window = Control.new()
	_window.name = "Picture"
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)
	_sky = Backdrop.new()
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(_sky)
	# Backdrop anchors itself full-rect; here it is sized by _layout instead.
	_sky.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_sky.set_city(JourneyCatalog.POSTCARDS.get(postcard_id, {}).get("city", "sarajevo"))
	_roof = Rooftop.new()
	_roof.sarajevo_facade = Rooftop.SarajevoFacade.MAHALA
	_window.add_child(_roof)
	_roof.setup(RooftopGeometry.new(ROOF))
	_roof.set_jump_target(false)
	_cat = Cat.new()
	_cat.set_state(Cat.State.RESTING)
	_cat.facing = 1.0
	_window.add_child(_cat)
	# The stamp sits on its own layer above the picture.
	_stamp = Control.new()
	_stamp.name = "Stamp"
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(func() -> void: _draw_stamp(_stamp, Rect2(Vector2(10.0, 12.0), Vector2(52.0, 62.0))))
	add_child(_stamp)
	resized.connect(_layout)
	_layout()
	_sync()


func refresh_costume() -> void:
	if _cat != null:
		_cat.set_costume(Collection.selected("cat"), Collection.selected("scarf"))


func _sync() -> void:
	if _window != null:
		_window.visible = not sealed
		_stamp.visible = not sealed
	refresh_costume()
	queue_redraw()


func _layout() -> void:
	if _window == null:
		return
	var inner := Rect2(Vector2(BORDER, BORDER), size - Vector2(BORDER, BORDER) * 2.0)
	_window.position = inner.position
	_window.size = inner.size
	# The sky is painted taller than the window so the low sun and the
	# city's skyline layers sit behind the roof, like the title screen.
	var sky_h := inner.size.y * 1.9
	_sky.position = Vector2(0.0, inner.size.y - sky_h * 0.62)
	_sky.size = Vector2(inner.size.x, sky_h)
	_stamp.position = Vector2(size.x - BORDER - 72.0, BORDER)
	_stamp.size = Vector2(72.0, 90.0)
	var s := clampf(inner.size.y / 300.0, 0.45, 1.2)
	_roof.scale = Vector2.ONE * 0.62 * s
	_roof.position = Vector2(inner.size.x * 0.5, inner.size.y * 0.64)
	_cat.scale = Vector2.ONE * 1.25 * s
	_cat.position = _roof.position + Iso.project(_roof.geometry.landing_center) * _roof.scale.x + Vector2(0.0, -2.0 * s)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiDraw.soft_shadow(self, r.grow(-2.0), 10, Pal.with_alpha(Pal.DEEP_NAVY, 0.45), 10.0, 3)
	UiDraw.round_rect(self, r, 10, Pal.CREAM)
	UiDraw.round_rect(self, r.grow(-5.0), 7, Color(0, 0, 0, 0), Pal.with_alpha(Pal.TERRACOTTA, 0.35), 1)
	if sealed:
		var inner := r.grow(-BORDER)
		UiDraw.round_rect(self, inner, 6, Pal.mix(Pal.CREAM, Pal.STONE, 0.45))
		var c := inner.get_center()
		var w := minf(inner.size.x * 0.34, 120.0)
		var h := w * 0.62
		var env := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
		UiDraw.round_rect(self, env, 4, Pal.with_alpha(Pal.TERRACOTTA, 0.16), Pal.with_alpha(Pal.TERRACOTTA, 0.55), 2)
		draw_polyline(PackedVector2Array([env.position, c + Vector2(0, h * 0.08), Vector2(env.end.x, env.position.y)]), Pal.with_alpha(Pal.TERRACOTTA, 0.55), 2.0, true)
		UiDraw.diamond(self, c + Vector2(0, h * 0.08), 7.0, Pal.with_alpha(Pal.TERRACOTTA, 0.8))
		return


## A small stamp with a perforated edge and the KROVOVI cat, plus a postmark.
func _draw_stamp(ci: CanvasItem, s: Rect2) -> void:
	UiDraw.round_rect(ci, s.grow(3.0), 3, Pal.CREAM)
	var dots := 7
	for i in dots:
		var t := (float(i) + 0.5) / float(dots)
		for p: Vector2 in [Vector2(s.position.x + s.size.x * t, s.position.y - 3.0), Vector2(s.position.x + s.size.x * t, s.end.y + 3.0)]:
			ci.draw_circle(p, 1.6, Pal.with_alpha(Pal.STONE_DARK, 0.6))
	UiDraw.round_rect(ci, s, 2, Pal.TERRACOTTA)
	UiDraw.round_rect(ci, s.grow(-4.0), 2, Pal.mix(Pal.TERRACOTTA, Pal.DUSK_ROSE, 0.5))
	UiDraw.star(ci, s.get_center() + Vector2(0, -8.0), 9.0, Pal.AMBER)
	UiDraw.paw(ci, s.get_center() + Vector2(0, 14.0), 9.0, Pal.with_alpha(Pal.CREAM, 0.85))
	var pm := s.position + Vector2(-26.0, s.size.y * 0.62)
	for k in 3:
		var y := pm.y + (k - 1) * 7.0
		ci.draw_line(Vector2(pm.x - 30.0, y), Vector2(pm.x + 14.0, y), Pal.with_alpha(Pal.CREAM, 0.3), 1.5, true)
	ci.draw_arc(pm + Vector2(-8.0, 0.0), 15.0, 0.0, TAU, 28, Pal.with_alpha(Pal.CREAM, 0.34), 1.5, true)
