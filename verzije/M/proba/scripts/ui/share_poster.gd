class_name SharePoster
extends Control
## Deterministic locally rendered score card. Contains no IDs or device info.
var result: Dictionary
var _backdrop: Backdrop
var _stage: Node2D


func build(entry: Dictionary, dimensions: Vector2i) -> void:
	result = entry.duplicate(true)
	size = Vector2(dimensions)
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	_backdrop.size = size
	_backdrop.set_city(str(result.get("city", "sarajevo")))
	_backdrop.set_process(false)
	var r := Rooftop.new()
	var def := preload("res://resources/rooftops/terracotta_wide.tres")
	var city := str(result.get("city", "sarajevo"))
	_stage = Node2D.new()
	_stage.position = Vector2(size.x * 0.5, size.y * 0.53)
	_stage.scale = Vector2.ONE * (1.85 if size.y > size.x else 1.52)
	add_child(_stage)
	_stage.add_child(r)
	r.setup(RooftopGeometry.new(CollectionCatalog.dress_roof(def, city)))
	r.set_jump_target(false)
	var cat := Cat.new()
	_stage.add_child(cat)
	cat.set_state(Cat.State.RESTING)
	cat.set_costume(str(result.get("cat", "black")), str(result.get("scarf", "dusk")))
	cat.scale = Vector2.ONE * 1.56
	cat.position = Vector2(8, -10)
	cat.set_process(false)
	var typography := Node2D.new()
	typography.draw.connect(func(): _draw_poster(typography))
	add_child(typography)
	typography.queue_redraw()


func _text(node: Node2D, line: String, y: float, font: Font, font_size: int, ink: Color) -> void:
	node.draw_string(font, Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, ink)


func _draw_poster(node: Node2D) -> void:
	var h := size.y
	var w := size.x
	var wordmark := Typo.wordmark()
	var sans := Typo.ui_semibold()
	var tracking := Typo.with_spacing(Typo.ui_medium(), 5)
	var city := Loc.t("collection.item." + str(result.get("city", "sarajevo")))
	var mode := str(result.get("route_id", "endless"))
	var badge := Loc.t("share.mode." + mode)
	node.draw_rect(Rect2(Vector2(37, 38), size - Vector2(74, 76)), Pal.with_alpha(Pal.AMBER, 0.46), false, 3.0)
	_text(node, city.to_upper() + "  ·  " + Loc.t("collection.dusk"), h * 0.113, tracking, 32, Pal.AMBER)
	_text(node, "KROVOVI", h * 0.229, wordmark, 153, Pal.CREAM)
	_text(node, badge.to_upper(), h * 0.286, tracking, 30, Pal.CREAM)
	var y := h * 0.685
	UiDraw.round_rect(node, Rect2(101, y, w - 202, h * 0.238), 31, Pal.with_alpha(Pal.DEEP_NAVY, 0.92), Pal.with_alpha(Pal.AMBER, 0.4), 2)
	_text(node, Loc.t("hud.score").to_upper(), y + h * 0.045, tracking, 26, Pal.AMBER)
	_text(node, str(result.get("score", 0)), y + h * 0.126, wordmark, 120 if h > w else 88, Pal.CREAM)
	_text(node, Loc.t("share.numbers", [int(result.get("jumps", 0)), int(result.get("perfects", 0))]), y + h * 0.175, sans, 32, Pal.CREAM)
	var seed_code := ChallengeRules.friend_code(int(result.seed)) if result.has("seed") else ""
	_text(node, seed_code, y + h * 0.212, tracking, 22, Pal.AMBER)
	_text(node, Loc.t("share.local"), h * 0.959, tracking, 20, Pal.LAVENDER)
