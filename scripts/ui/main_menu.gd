class_name MainMenu
extends Control
## Home screen: the KROVOVI wordmark over the living city, the selected cat on
## a dressed rooftop, a quiet mode selector, one Play button, the coin balance,
## a gear for Settings and the bottom navigation (Home, Worlds, Cats,
## Challenges).

signal play_pressed
signal bonus_pressed
signal endless_pressed
signal collection_pressed
signal cats_pressed
signal challenges_pressed
signal settings_pressed

const ROOF_DEF_PATH := "res://resources/rooftops/terracotta_wide.tres"
const MODES := ["endless", "main", "bonus"]
const MODE_KEY := "menu_mode"

var _stage: Node2D
var _roof: Rooftop
var _cat: Cat

var _overline: Label
var _wordmark_font: Font
var _wordmark: Label
var _subtitle: Label
var _coins: CoinChip
var _gear: SoftButton
var _best_chip: BestChip
## Mode chips: Endless, Classic (the main route) and Bonus.
var _endless_btn: SoftButton
var _play_btn: SoftButton
var _bonus_btn: SoftButton
var _bonus_note: Label
var _go_btn: SoftButton
var _nav: NavBar
var _shade: Shade
var mode := "endless"
var safe_top := 52.0
var safe_bottom := 36.0
var _t: float = 0.0
var _greet := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode = str(Save.get_value(MODE_KEY))
	if not mode in MODES:
		mode = "endless"
	_build_stage()
	_build_ui()
	Loc.language_changed.connect(_on_language_changed)
	Save.best_changed.connect(_on_best_changed)
	resized.connect(_layout)
	visibility_changed.connect(func() -> void:
		if visible:
			_greet = 0.0)
	refresh()
	_layout()


func _build_stage() -> void:
	_stage = Node2D.new()
	_stage.name = "Stage"
	add_child(_stage)
	var def: RooftopDef = load(ROOF_DEF_PATH)
	var geo := RooftopGeometry.new(def, Vector2.ZERO, 0)
	_roof = Rooftop.new()
	_roof.name = "MenuRoof"
	_roof.fade_facade = true
	_stage.add_child(_roof)
	_roof.setup(geo)
	_cat = Cat.new()
	_cat.name = "RestingCat"
	_cat.z_index = 20
	_cat.set_state(Cat.State.RESTING)
	# A touch larger than in play: the selected cat is the star of the home screen.
	_cat.scale = Vector2.ONE * 1.45
	_stage.add_child(_cat)
	_cat.position = Iso.project(geo.landing_center) + Vector2(2.0, -2.0)
	# The cat looks out over the old town, toward the setting sun.
	_cat.facing = 1.0


func _build_ui() -> void:
	_shade = Shade.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_coins = CoinChip.new()
	add_child(_coins)
	_gear = SoftButton.new()
	_gear.name = "Settings"
	_gear.kind = SoftButton.Kind.ICON
	_gear.icon_name = "gear"
	_gear.custom_minimum_size = Vector2(56, 56)
	_gear.pressed.connect(func() -> void: settings_pressed.emit())
	add_child(_gear)

	_overline = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 6.0), 18, Pal.with_alpha(Pal.AMBER, 0.92), HORIZONTAL_ALIGNMENT_CENTER, false)
	add_child(_overline)
	_wordmark_font = Typo.with_spacing(Typo.wordmark(), 6.0)
	_wordmark = Typo.label("KROVOVI", _wordmark_font, 112, Pal.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	_wordmark.add_theme_color_override("font_shadow_color", Pal.with_alpha(Pal.DEEP_NAVY, 0.45))
	_wordmark.add_theme_constant_override("shadow_offset_y", 5)
	_wordmark.add_theme_constant_override("shadow_outline_size", 18)
	add_child(_wordmark)
	_subtitle = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 12.0), 18, Pal.with_alpha(Pal.CREAM, 0.7), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_subtitle)

	_endless_btn = _mode_chip("Endless", "endless")
	_play_btn = _mode_chip("Classic", "main")
	_play_btn.tooltip_text = Loc.t("a11y.play")
	_bonus_btn = _mode_chip("BonusRoute", "bonus")
	_bonus_note = Typo.label("", Typo.ui_regular(), 18, Pal.with_alpha(Pal.CREAM, 0.62), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_bonus_note)
	_best_chip = BestChip.new()
	_best_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_best_chip)

	_go_btn = SoftButton.new()
	_go_btn.name = "Play"
	_go_btn.kind = SoftButton.Kind.PRIMARY
	_go_btn.icon_name = "play"
	_go_btn.font_size = 34
	_go_btn.sound = "ui_confirm"
	_go_btn.pressed.connect(_start_selected)
	add_child(_go_btn)

	_nav = NavBar.new()
	_nav.selected.connect(_on_nav)
	add_child(_nav)


func _mode_chip(node_name: String, id: String) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.CHIP
	b.font_size = 21
	b.custom_minimum_size = Vector2(120, 52)
	b.pressed.connect(func() -> void: select_mode(id))
	add_child(b)
	return b


func select_mode(id: String) -> void:
	if not id in MODES or (id == "bonus" and not Save.bonus_unlocked()):
		return
	mode = id
	Save.set_value(MODE_KEY, id)
	refresh()


func _start_selected() -> void:
	match mode:
		"main":
			play_pressed.emit()
		"bonus":
			bonus_pressed.emit()
		_:
			endless_pressed.emit()


func _on_nav(id: String) -> void:
	match id:
		"worlds":
			collection_pressed.emit()
		"cats":
			cats_pressed.emit()
		"challenges":
			challenges_pressed.emit()


## Drop keyboard focus before the menu is hidden so Space (the jump key) can
## never activate the hidden Play button during gameplay.
func release_menu_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func refresh() -> void:
	var city := Collection.selected("city")
	_overline.text = Loc.t("collection.item." + city).to_upper() + "  ·  " + Loc.t("atmosphere." + Atmosphere.current()).to_upper()
	_coins.value = Collection.balance()
	_gear.tooltip_text = Loc.t("settings.title")
	_cat.set_costume(Collection.selected("cat"), Collection.selected("scarf"))
	_roof.def = CollectionCatalog.dress_roof(_roof.geometry.def, city, 1)
	_roof.lit_chance = Atmosphere.lit_chance()
	_roof.queue_redraw()
	_subtitle.text = Loc.t("brand.subtitle")
	var unlocked := Save.bonus_unlocked()
	if mode == "bonus" and not unlocked:
		mode = "endless"
	_endless_btn.text = Loc.t("menu.endless")
	_endless_btn.tooltip_text = Loc.t("menu.endless")
	_play_btn.text = Loc.t("menu.classic")
	_play_btn.tooltip_text = Loc.t("a11y.play")
	_bonus_btn.disabled = not unlocked
	_bonus_btn.text = Loc.t("menu.mode_bonus")
	_bonus_btn.icon_name = "" if unlocked else "lock"
	_bonus_btn.tooltip_text = Loc.t("menu.bonus" if unlocked else "menu.bonus_requirement")
	for pair: Array in [[_endless_btn, "endless"], [_play_btn, "main"], [_bonus_btn, "bonus"]]:
		var chip: SoftButton = pair[0]
		chip.kind = SoftButton.Kind.CHIP_ON if mode == pair[1] else SoftButton.Kind.CHIP
	_bonus_note.text = Loc.t("menu.bonus_record", [Save.best_score("bonus")]) if unlocked else Loc.t("menu.bonus_requirement")
	_bonus_note.visible = not unlocked or mode == "bonus"
	_best_chip.caption = Loc.t("menu.best").to_upper()
	_best_chip.value = Save.best_score(mode)
	_best_chip.queue_redraw()
	_go_btn.text = Loc.t("menu.play")
	_go_btn.tooltip_text = Loc.t("a11y.play")
	_nav.set_labels([Loc.t("nav.home"), Loc.t("nav.worlds"), Loc.t("nav.cats"), Loc.t("nav.challenges")])
	_layout()


func _on_language_changed(_lang: String) -> void:
	refresh()


func _on_best_changed(_best: int) -> void:
	_best_chip.value = Save.best_score(mode)
	_best_chip.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_greet = minf(1.0, _greet + delta * 1.4)
	var e := 1.0 - pow(1.0 - _greet, 3.0)
	# The title settles in once, then breathes very slightly.
	_wordmark.modulate = Color(1, 1, 1, e * (0.97 + 0.03 * sin(_t * 1.1)))
	_overline.modulate.a = e
	_subtitle.modulate.a = e
	queue_redraw()


func _draw() -> void:
	if _subtitle == null:
		return
	# The roofline mark between the wordmark and ROOFTOPS.
	var c := Vector2(size.x * 0.5, _subtitle.position.y - 10.0)
	var a := _subtitle.modulate.a
	UiDraw.roofline(self, c, 64.0, Pal.with_alpha(Pal.AMBER, 0.85 * a), 2.4)
	draw_line(c + Vector2(-150, 6), c + Vector2(-46, 6), Pal.with_alpha(Pal.CREAM, 0.18 * a), 1.2, true)
	draw_line(c + Vector2(46, 6), c + Vector2(150, 6), Pal.with_alpha(Pal.CREAM, 0.18 * a), 1.2, true)


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or _wordmark == null:
		return
	var cx := w * 0.5
	var top := safe_top + 8.0
	_coins.size = _coins.custom_minimum_size
	_coins.position = Vector2(24.0, top + 3.0)
	_gear.size = Vector2(56, 56)
	_gear.position = Vector2(w - 80.0, top)

	_overline.position = Vector2(0, top + 82.0)
	_overline.size = Vector2(w, 26)
	var max_wm_w := w - 64.0
	var wm_size := 112
	var measured := _wordmark_font.get_string_size("KROVOVI", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x
	if measured > max_wm_w:
		wm_size = int(floor(float(wm_size) * max_wm_w / measured))
	if _wordmark.get_theme_font_size("font_size") != wm_size:
		_wordmark.add_theme_font_size_override("font_size", wm_size)
	_wordmark.position = Vector2(0, top + 102.0)
	_wordmark.size = Vector2(w, 130)
	_subtitle.position = Vector2(0, top + 250.0)
	_subtitle.size = Vector2(w, 26)

	# Bottom block, from the bottom up: navigation, Play, best, modes.
	var nav_h := 84.0 + safe_bottom * 0.6
	_nav.position = Vector2(0, h - nav_h)
	_nav.size = Vector2(w, nav_h)
	_nav.bar_h = 84.0
	var col_w := minf(w - 64.0, 520.0)
	var x0 := cx - col_w * 0.5
	_go_btn.size = Vector2(col_w, 88)
	_go_btn.position = Vector2(x0, _nav.position.y - 36.0 - 88.0)
	_best_chip.size = Vector2(col_w, 34)
	_best_chip.position = Vector2(x0, _go_btn.position.y - 48.0)
	var chip_w := (col_w - 16.0) / 3.0
	var chips_y := _best_chip.position.y - 64.0
	for i in 3:
		var chip: SoftButton = [_endless_btn, _play_btn, _bonus_btn][i]
		chip.size = Vector2(chip_w, 52)
		chip.position = Vector2(x0 + float(i) * (chip_w + 8.0), chips_y)
	_bonus_note.size = Vector2(w - 32.0, 26.0)
	_bonus_note.position = Vector2(16.0, chips_y - 34.0)

	# The roof sits in the band between title and controls; its facade sinks
	# into the shade that keeps the controls legible over any city.
	var title_bottom := top + 290.0
	var band := _bonus_note.position.y - title_bottom
	var s := clampf((w - 64.0) / 452.0, 0.8, 1.1) * clampf(band / 520.0, 0.7, 1.0)
	_stage.scale = Vector2(s, s)
	_stage.position = Vector2(cx, title_bottom + band * 0.46)
	_shade.position = Vector2(0, _stage.position.y + 40.0 * s)
	_shade.size = Vector2(w, h - _shade.position.y)
	queue_redraw()


# ---------------------------------------------------------------------------
## One quiet line: a star, the caption and the record for the chosen mode.
class BestChip:
	extends Control
	var value: int = 0
	var caption: String = "BEST"

	func _draw() -> void:
		var h := size.y
		var f_cap: Font = Typo.with_spacing(Typo.ui_medium(), 3.0)
		var f_num: Font = Typo.ui_semibold()
		var cap_size := f_cap.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		var num_text := str(value) if value > 0 else "—"
		var num_size := f_num.get_string_size(num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		var total := 18.0 + 10.0 + cap_size.x + 12.0 + num_size.x
		var x := (size.x - total) * 0.5
		UiDraw.star(self, Vector2(x + 8.0, h * 0.5), 8.0, Pal.AMBER)
		draw_string(f_cap, Vector2(x + 28.0, Typo.baseline(f_cap, 17, h)), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Pal.with_alpha(Pal.CREAM, 0.66))
		draw_string(f_num, Vector2(x + 28.0 + cap_size.x + 12.0, Typo.baseline(f_num, 24, h)), num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Pal.AMBER if value > 0 else Pal.with_alpha(Pal.CREAM, 0.55))


## Vertical fade to the night ink below the rooftop stage.
class Shade:
	extends Control

	func _draw() -> void:
		var clear := Color(Pal.DEEP_NAVY, 0.0)
		var deep := Color(Pal.DEEP_NAVY, 0.94)
		var mid := size.y * 0.42
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, mid), Vector2(0, mid)]),
			PackedColorArray([clear, clear, deep, deep]))
		draw_rect(Rect2(0, mid, size.x, size.y - mid), deep)


## Bottom navigation: four drawn icons with short labels; Home is current.
class NavBar:
	extends Control
	signal selected(id: String)
	const IDS := ["home", "worlds", "cats", "challenges"]
	const ICONS := ["home", "worlds", "cat", "flag"]
	var bar_h := 84.0
	var _items: Array[BaseButton] = []
	var _labels: Array = ["", "", "", ""]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		for i in IDS.size():
			var b := NavItem.new()
			b.name = "Nav_" + IDS[i]
			b.icon_kind = ICONS[i]
			b.active = i == 0
			b.pressed.connect(func() -> void:
				Audio.play_sfx("ui_click")
				selected.emit(IDS[i]))
			add_child(b)
			_items.append(b)
		resized.connect(_place)

	func set_labels(labels: Array) -> void:
		_labels = labels
		for i in _items.size():
			(_items[i] as NavItem).label = str(labels[i])
			_items[i].tooltip_text = str(labels[i])
			_items[i].queue_redraw()

	func _place() -> void:
		var w := size.x / float(maxi(1, _items.size()))
		for i in _items.size():
			_items[i].position = Vector2(w * float(i), 0)
			_items[i].size = Vector2(w, bar_h)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiDraw.INK, 0.94))
		draw_line(Vector2(0, 0.5), Vector2(size.x, 0.5), UiDraw.HAIRLINE, 1.0)


class NavItem:
	extends BaseButton
	var icon_kind := "home"
	var label := ""
	var active := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var col := Pal.AMBER if active else Pal.with_alpha(Pal.CREAM, 0.82 if is_hovered() or has_focus() else 0.6)
		UiDraw.icon(self, icon_kind, Vector2(size.x * 0.5, 30.0), 30.0, col, 2.4)
		var f := Typo.ui_medium()
		draw_string(f, Vector2(0, 70.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, col)
		if active:
			draw_line(Vector2(size.x * 0.5 - 14.0, 1.5), Vector2(size.x * 0.5 + 14.0, 1.5), Pal.AMBER, 3.0, true)
