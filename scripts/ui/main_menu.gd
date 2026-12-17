class_name MainMenu
extends Control
## Home screen on matte cream paper: coins and Settings on top, the
## "Krovovi" wordmark with the selected city, a card with the selected cat
## standing on a painted building of that city, the mode tabs with the record,
## one terracotta Play button and the text navigation (Play, Worlds, Cats,
## Challenges).

signal play_pressed
signal bonus_pressed
signal endless_pressed
signal collection_pressed
signal cats_pressed
signal challenges_pressed
signal settings_pressed

const MODES := ["endless", "main", "bonus"]
const MODE_KEY := "menu_mode"
const WORDMARK := "Krovovi"

var _card: CityCard
var _cat: Cat

var _wordmark_font: Font
var _wordmark: Label
var _subtitle: Label
var _coins: CoinChip
var _gear: SoftButton
var _best_chip: BestChip
## Mode tabs: Endless, Classic (the main route) and Bonus.
var _endless_btn: SoftButton
var _play_btn: SoftButton
var _bonus_btn: SoftButton
var _bonus_note: Label
var _go_btn: SoftButton
var _nav: NavBar
var mode := "endless"
var safe_top := 52.0
var safe_bottom := 36.0
var _t: float = 0.0
var _greet := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mode = str(Save.get_value(MODE_KEY))
	if not mode in MODES:
		mode = "endless"
	_build_ui()
	Loc.language_changed.connect(_on_language_changed)
	Save.best_changed.connect(_on_best_changed)
	resized.connect(_layout)
	visibility_changed.connect(func() -> void:
		if visible:
			_greet = 0.0)
	refresh()
	_layout()


func _build_ui() -> void:
	_coins = CoinChip.new()
	_coins.paper = true
	add_child(_coins)
	_gear = SoftButton.new()
	_gear.name = "Settings"
	_gear.paper = true
	_gear.kind = SoftButton.Kind.GHOST
	_gear.font_size = 21
	_gear.custom_minimum_size = Vector2(140, 56)
	_gear.pressed.connect(func() -> void: settings_pressed.emit())
	add_child(_gear)

	_wordmark_font = Typo.display(760.0, 144.0, 0.0, 0.0)
	_wordmark = Typo.label(WORDMARK, _wordmark_font, 132, UiDraw.PAPER_INK, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_wordmark)
	_subtitle = Typo.label("", Typo.ui_regular(), 26, UiDraw.PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_subtitle)

	_card = CityCard.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_cat = Cat.new()
	_cat.name = "RestingCat"
	_cat.set_state(Cat.State.RESTING)
	_cat.facing = 1.0
	_card.add_child(_cat)
	_card.cat = _cat

	_endless_btn = _mode_chip("Endless", "endless")
	_play_btn = _mode_chip("Classic", "main")
	_play_btn.tooltip_text = Loc.t("a11y.play")
	_bonus_btn = _mode_chip("BonusRoute", "bonus")
	_bonus_note = Typo.label("", Typo.ui_regular(), 18, UiDraw.PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_bonus_note)
	_best_chip = BestChip.new()
	_best_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_best_chip)

	_go_btn = SoftButton.new()
	_go_btn.name = "Play"
	_go_btn.paper = true
	_go_btn.kind = SoftButton.Kind.PRIMARY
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
	b.paper = true
	b.kind = SoftButton.Kind.CHIP
	b.font_size = 22
	b.custom_minimum_size = Vector2(110, 56)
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
	_subtitle.text = Loc.t("collection.item." + city) + "  ·  " + Loc.t("atmosphere." + Atmosphere.current())
	_coins.value = Collection.balance()
	_gear.text = Loc.t("settings.title")
	_gear.tooltip_text = Loc.t("settings.title")
	_cat.set_costume(Collection.selected("cat"), Collection.selected("scarf"))
	_card.set_city(city)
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
	_bonus_note.visible = not unlocked
	_best_chip.caption = Loc.t("menu.best")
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
	if _greet < 1.0:
		_greet = minf(1.0, _greet + delta * 1.6)
		var e := 1.0 - pow(1.0 - _greet, 3.0)
		_wordmark.modulate.a = e
		_subtitle.modulate.a = e
		_card.modulate.a = e
		_card.rise = (1.0 - e) * 18.0
		_card.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiDraw.PAPER)


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or _wordmark == null:
		return
	var col_w := minf(w - 96.0, 560.0)
	var x0 := (w - col_w) * 0.5
	var top := safe_top + 8.0
	_coins.size = _coins.custom_minimum_size
	_coins.position = Vector2(x0, top + 3.0)
	_gear.size = Vector2(160, 56)
	_gear.position = Vector2(x0 + col_w - 160.0 + 12.0, top)

	var wm_size := 132
	var measured := _wordmark_font.get_string_size(WORDMARK, HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x
	if measured > col_w:
		wm_size = int(floor(float(wm_size) * col_w / measured))
	if _wordmark.get_theme_font_size("font_size") != wm_size:
		_wordmark.add_theme_font_size_override("font_size", wm_size)
	_wordmark.position = Vector2(x0 - 4.0, top + 70.0)
	_wordmark.size = Vector2(col_w, float(wm_size) * 1.25)
	_subtitle.position = Vector2(x0, _wordmark.position.y + _wordmark.size.y - 4.0)
	_subtitle.size = Vector2(col_w, 34)

	# Bottom block, from the bottom up: navigation, Play, modes.
	var nav_h := 92.0 + safe_bottom * 0.6
	_nav.position = Vector2(0, h - nav_h)
	_nav.size = Vector2(w, nav_h)
	_nav.bar_h = 92.0
	_nav.inset = x0
	_go_btn.size = Vector2(col_w, 96)
	_go_btn.position = Vector2(x0, _nav.position.y - 40.0 - 96.0)
	var chips_y := _go_btn.position.y - 22.0 - 56.0
	var chip_x := x0 - 10.0
	for chip: SoftButton in [_endless_btn, _play_btn, _bonus_btn]:
		var tw := Typo.ui_semibold().get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chip.font_size).x
		var cw := tw + (40.0 if chip.icon_name.is_empty() else 70.0)
		chip.size = Vector2(cw, 56)
		chip.position = Vector2(chip_x, chips_y)
		chip_x += cw
	_best_chip.size = Vector2(maxf(120.0, x0 + col_w - chip_x), 56)
	_best_chip.position = Vector2(x0 + col_w - _best_chip.size.x, chips_y)
	_bonus_note.size = Vector2(col_w, 24.0)
	_bonus_note.position = Vector2(x0, chips_y + 52.0)

	var card_top := _subtitle.position.y + 52.0
	_card.position = Vector2(x0, card_top)
	_card.size = Vector2(col_w, maxf(160.0, chips_y - 18.0 - card_top))
	_card.queue_redraw()
	queue_redraw()


# ---------------------------------------------------------------------------
## The record for the chosen mode, right-aligned beside the mode tabs.
class BestChip:
	extends Control
	var value: int = 0
	var caption: String = "Best"

	func _draw() -> void:
		var f := Typo.ui_regular()
		var t := caption + " " + (str(value) if value > 0 else "—")
		draw_string(f, Vector2(0, Typo.baseline(f, 21, size.y)), t, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 21, UiDraw.PAPER_MUTED)


## A sand card holding one painted building of the selected city with the
## selected cat standing on its flat roof.
class CityCard:
	extends Control
	var cat: Cat
	var rise := 0.0
	var _name := ""

	func set_city(city: String) -> void:
		var names := ArtBuilding.names_for(city)
		_name = names[0] if not names.is_empty() else ""
		queue_redraw()

	func _draw() -> void:
		UiDraw.round_rect(self, Rect2(Vector2.ZERO, size), 28, UiDraw.PAPER_CARD)
		if _name.is_empty():
			return
		var c := ArtBuilding.calibration(_name, false)
		var tex := ArtBuilding.texture(_name)
		var img: Vector2 = c.size
		var s := minf((size.x - 72.0) / img.x, (size.y - 64.0) / img.y)
		var origin := Vector2((size.x - img.x * s) * 0.5, (size.y - img.y * s) * 0.5 + 10.0 + rise)
		draw_texture_rect(tex, Rect2(origin, img * s), false)
		if cat != null:
			var roof: Vector2 = (c.top + c.right + c.front + c.left) * 0.25
			cat.position = origin + roof * s + Vector2(0, 4.0 * s)
			cat.scale = Vector2.ONE * s * 0.62


## Text navigation on paper: a hairline with a terracotta mark over the
## current tab.
class NavBar:
	extends Control
	signal selected(id: String)
	const IDS := ["home", "worlds", "cats", "challenges"]
	var bar_h := 92.0
	var inset := 48.0
	var _items: Array[BaseButton] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		for i in IDS.size():
			var b := NavItem.new()
			b.name = "Nav_" + IDS[i]
			b.active = i == 0
			b.pressed.connect(func() -> void:
				Audio.play_sfx("ui_click")
				selected.emit(IDS[i]))
			add_child(b)
			_items.append(b)
		resized.connect(_place)

	func set_labels(labels: Array) -> void:
		for i in _items.size():
			(_items[i] as NavItem).label = str(labels[i])
			_items[i].tooltip_text = str(labels[i])
			_items[i].queue_redraw()

	func _place() -> void:
		var w := (size.x - inset * 2.0) / float(maxi(1, _items.size()))
		for i in _items.size():
			_items[i].position = Vector2(inset + w * float(i), 0)
			_items[i].size = Vector2(w, bar_h)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiDraw.PAPER)
		draw_line(Vector2(inset, 0.5), Vector2(size.x - inset, 0.5), UiDraw.PAPER_LINE, 1.5)


class NavItem:
	extends BaseButton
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
		var col := UiDraw.CLAY if active else UiDraw.PAPER_MUTED.lerp(UiDraw.PAPER_INK, 0.7 if is_hovered() or has_focus() else 0.0)
		var f := Typo.ui_semibold() if active else Typo.ui_regular()
		draw_string(f, Vector2(0, Typo.baseline(f, 22, size.y)), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, col)
		if active:
			draw_rect(Rect2(size.x * 0.5 - 18.0, -2.0, 36.0, 5.0), UiDraw.CLAY)
		if has_focus():
			draw_rect(Rect2(Vector2(6, 10), size - Vector2(12, 20)), UiDraw.CLAY, false, 2.0)
