class_name CollectionScreen
extends ModalOverlay
## Full-screen collection: a live preview of the cat on a dressed roof in the
## chosen city, a card grid with owned / selected / locked states and honest
## coin prices, a purchase confirmation and a small unlock celebration.
## Everything here is cosmetic: no item changes physics, collision or timing.

const GROUPS := ["cat", "scarf", "city"]
const PREVIEW_ROOF := preload("res://resources/rooftops/terracotta_small.tres")

var group := "city"
var current_item := ""
var _tabs: Dictionary = {}
var _preview: Control
var _city_view: Backdrop
var _cat_view: Cat
var _preview_roof: Rooftop
var _burst: Burst
var _item_name: Label
var _item_note: Label
var _use: SoftButton
var _status: Label
var _grid: GridContainer
var _cards: Array[ItemCard] = []
var _confirm: ConfirmSheet


func _init() -> void:
	_fullscreen = true
	_max_width = 640.0
	_pad_x = 24.0


func _build_content() -> void:
	content.add_theme_constant_override("separation", 12)
	add_header()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for g: String in GROUPS:
		var tab := SoftButton.new()
		tab.kind = SoftButton.Kind.CHIP
		tab.font_size = 21
		tab.custom_minimum_size = Vector2(0, 52)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void: _select_group(g))
		row.add_child(tab)
		_tabs[g] = tab

	_preview = Control.new()
	_preview.custom_minimum_size.y = 286
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_preview)
	_city_view = Backdrop.new()
	_preview.add_child(_city_view)
	_city_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_roof = Rooftop.new()
	_preview.add_child(_preview_roof)
	_preview_roof.setup(RooftopGeometry.new(PREVIEW_ROOF))
	_preview_roof.scale = Vector2.ONE * 1.05
	_preview_roof.fade_facade = true
	_preview_roof.set_jump_target(false)
	_cat_view = Cat.new()
	_cat_view.scale = Vector2.ONE * 1.55
	_cat_view.set_state(Cat.State.RESTING)
	_preview.add_child(_cat_view)
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.add_child(_burst)
	_preview.resized.connect(_layout_preview)

	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	content.add_child(info)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 0)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(copy)
	_item_name = Typo.label("", Typo.heading_soft(), 36, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	copy.add_child(_item_name)
	_item_note = Typo.label("", Typo.ui_regular(), 19, Pal.with_alpha(Pal.CREAM, 0.66), HORIZONTAL_ALIGNMENT_LEFT)
	_item_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(_item_note)
	_use = SoftButton.new()
	_use.font_size = 23
	_use.custom_minimum_size = Vector2(212, 64)
	_use.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_use.sound = "ui_confirm"
	_use.pressed.connect(_on_use_pressed)
	info.add_child(_use)
	_status = Typo.label("", Typo.ui_medium(), 19, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	content.add_child(_status)
	_status.hide()

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	_confirm = ConfirmSheet.new()
	_confirm.z_index = 5
	add_child(_confirm)
	_confirm.confirmed.connect(func() -> void: _on_action("use"))
	action.connect(_on_action)


func _layout_preview() -> void:
	_preview_roof.position = _preview.size * Vector2(0.50, 0.6)
	_cat_view.position = _preview_roof.position + Vector2(-10, -6)
	_burst.origin = _cat_view.position + Vector2(0, -60)


func show_collection(start_group: String = "city") -> void:
	get_viewport().gui_release_focus()
	_status.text = ""
	group = start_group if start_group in GROUPS else "city"
	current_item = Collection.selected(group)
	_rebuild_grid()
	open()


func close_immediately() -> void:
	if _confirm != null:
		_confirm.hide()
	super.close_immediately()


func _select_group(next_group: String) -> void:
	group = next_group
	current_item = Collection.selected(group)
	_status.text = ""
	_rebuild_grid()
	refresh_texts()


func _move(delta: int) -> void:
	var ids := CollectionCatalog.entries(group).keys()
	current_item = str(ids[posmod(ids.find(current_item) + delta, ids.size())])
	_status.text = ""
	refresh_texts()


func _pick(item: String) -> void:
	current_item = item
	_status.text = ""
	_cat_view.set_state(Cat.State.IDLE)
	_cat_view.set_state(Cat.State.RESTING)
	refresh_texts()


func _on_use_pressed() -> void:
	if Collection.ledger.has_item(group, current_item):
		_on_action("use")
		return
	var price := CollectionCatalog.price(group, current_item)
	_confirm.ask(Loc.t("collection.confirm_title", [Loc.t("collection.item." + current_item)]),
		Loc.t("collection.confirm_body", [price, Collection.balance() - price]),
		Loc.t("collection.confirm_yes"), Loc.t("collection.confirm_no"))


func _on_action(id: String) -> void:
	if id == "close":
		_confirm.hide()
		close()
	elif id == "use":
		var was_locked := not Collection.ledger.has_item(group, current_item)
		if Collection.choose(group, current_item, was_locked):
			_status.text = Loc.t("collection.unlocked") if was_locked else ""
			if was_locked:
				_celebrate()
		else:
			_status.text = Loc.t("collection.save_error")
		refresh_texts()


func _celebrate() -> void:
	_burst.play()
	if group != "city":
		_cat_view.set_state(Cat.State.CELEBRATE)
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if is_instance_valid(_cat_view):
				_cat_view.set_state(Cat.State.RESTING))
	Audio.play_sfx("new_best")


func _rebuild_grid() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	for id: String in CollectionCatalog.entries(group).keys():
		var card := ItemCard.new()
		card.group = group
		card.item = id
		card.pressed.connect(_pick.bind(id))
		_grid.add_child(card)
		_cards.append(card)


func refresh_texts() -> void:
	if _use == null:
		return
	var ids := CollectionCatalog.entries(group).keys()
	if not current_item in ids:
		current_item = str(ids[0])
	set_header(Loc.t("collection.title"))
	for g: String in GROUPS:
		var tab: SoftButton = _tabs[g]
		tab.text = Loc.t("collection.tab." + g)
		tab.kind = SoftButton.Kind.CHIP_ON if group == g else SoftButton.Kind.CHIP
	_item_name.text = Loc.t("collection.item." + current_item)
	var city := current_item if group == "city" else Collection.selected("city")
	_city_view.set_city(city)
	_preview_roof.def = CollectionCatalog.dress_roof(PREVIEW_ROOF, city, 1)
	_preview_roof.queue_redraw()
	_cat_view.set_costume(current_item if group == "cat" else Collection.selected("cat"), current_item if group == "scarf" else Collection.selected("scarf"))
	_layout_preview()
	var selected := Collection.selected(group) == current_item
	var owned := Collection.ledger.has_item(group, current_item)
	var price := CollectionCatalog.price(group, current_item)
	_use.disabled = selected or not Collection.ledger.available or (not owned and Collection.balance() < price)
	_use.kind = SoftButton.Kind.SECONDARY if _use.disabled else SoftButton.Kind.PRIMARY
	_use.icon_name = "check" if selected else ("" if owned else "lock")
	_use.text = Loc.t("collection.selected") if selected else (Loc.t("collection.use") if owned else Loc.t("collection.unlock", [price]))
	if not owned:
		_item_note.text = Loc.t("collection.need", [price - Collection.balance()]) if price > Collection.balance() else Loc.t("collection.afford")
	elif group == "city":
		_item_note.text = Loc.t("collection.city." + current_item)
	else:
		_item_note.text = Loc.t("collection.cosmetic")
	_status.visible = not _status.text.is_empty()
	for card in _cards:
		card.owned = Collection.ledger.has_item(group, card.item)
		card.selected = Collection.selected(group) == card.item
		card.focused = card.item == current_item
		card.price = CollectionCatalog.price(group, card.item)
		card.caption = Loc.t("collection.item." + card.item)
		card.refresh()
	_queue_layout()


# ---------------------------------------------------------------------------
## Sparks and coins that rise from the cat when something is unlocked.
class Burst:
	extends Control
	var origin := Vector2.ZERO
	var _t := -1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func play() -> void:
		_t = 0.0

	func _process(delta: float) -> void:
		if _t < 0.0:
			return
		_t += delta
		if _t > 1.6:
			_t = -1.0
		queue_redraw()

	func _draw() -> void:
		if _t < 0.0:
			return
		var k := _t / 1.6
		var fade := 1.0 - k
		draw_arc(origin, 30.0 + 120.0 * k, 0.0, TAU, 40, Pal.with_alpha(Pal.AMBER, 0.5 * fade), 3.0 * fade + 0.5, true)
		for i in 14:
			var a := TAU * float(i) / 14.0 + 0.3
			var r := 26.0 + 150.0 * (1.0 - pow(1.0 - k, 2.0)) * (0.7 + 0.3 * float(i % 3) / 2.0)
			var p := origin + Vector2(cos(a), sin(a) * 0.8) * r + Vector2(0, 60.0 * k * k)
			if i % 3 == 0:
				UiDraw.coin(self, p, 7.0 * fade + 2.0)
			else:
				UiDraw.sparkle(self, p, 9.0 * fade + 1.0, Pal.with_alpha(Pal.AMBER if i % 2 else Pal.CREAM, fade))


## One collectible: a portrait, its name and a clear state.
class ItemCard:
	extends BaseButton
	var group := "cat"
	var item := ""
	var caption := ""
	var owned := false
	var selected := false
	var focused := false
	var price := 0
	var _cat: Cat

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 208)
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if group != "city":
			_cat = Cat.new()
			# Wardrobe cards zoom in so small accessories read clearly.
			_cat.scale = Vector2.ONE * (2.0 if group == "scarf" else 1.45)
			_cat.set_state(Cat.State.RESTING)
			add_child(_cat)
		resized.connect(_place)
		refresh()

	func _place() -> void:
		if _cat != null:
			_cat.position = Vector2(size.x * 0.5 - (22.0 if group == "scarf" else 4.0), size.y * 0.62)

	func refresh() -> void:
		if _cat != null:
			var coat := item if group == "cat" else Collection.selected("cat")
			var wear := item if group == "scarf" else Collection.selected("scarf")
			_cat.set_costume(coat, wear)
			_cat.modulate = Color(1, 1, 1, 1.0 if owned else 0.72)
		_place()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 22, Color(UiDraw.INK_RAISED, 0.96), Pal.with_alpha(Pal.AMBER, 0.9) if selected else (Pal.with_alpha(Pal.CREAM, 0.34) if focused else UiDraw.HAIRLINE), 3 if selected else (2 if focused else 1))
		if group == "city":
			_draw_city(Rect2(10, 10, size.x - 20, size.y - 64))
		else:
			# A small roof ledge under the cat.
			var y := size.y * 0.62 + 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(22, y + 8), Vector2(size.x * 0.5, y - 6), Vector2(size.x - 22, y + 8), Vector2(size.x * 0.5, y + 22)]), Pal.with_alpha(Pal.TERRACOTTA, 0.55))
		var f := Typo.ui_medium()
		draw_string(f, Vector2(0, size.y - 22), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, Pal.CREAM if owned else Pal.with_alpha(Pal.CREAM, 0.7))
		# State badge, top right.
		var b := Vector2(size.x - 26, 26)
		if selected:
			draw_circle(b, 15, Pal.AMBER)
			UiDraw.icon(self, "check", b, 20, UiDraw.INK, 2.6)
		elif owned:
			draw_circle(b, 14, Pal.with_alpha(Pal.CREAM, 0.14))
			UiDraw.icon(self, "check", b, 18, Pal.with_alpha(Pal.CREAM, 0.8), 2.2)
		else:
			var fs := Typo.ui_semibold()
			var txt := str(price)
			var tw := fs.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var pill := Rect2(size.x - tw - 52, 10, tw + 42, 32)
			UiDraw.round_rect(self, pill, 16, Color(UiDraw.INK, 0.9), UiDraw.HAIRLINE, 1)
			UiDraw.coin(self, pill.position + Vector2(16, 16), 8.5)
			draw_string(fs, pill.position + Vector2(30, Typo.baseline(fs, 18, 32)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Pal.AMBER if Collection.balance() >= price else Pal.with_alpha(Pal.CREAM, 0.6))
			UiDraw.icon(self, "lock", Vector2(24, 26), 20, Pal.with_alpha(Pal.CREAM, 0.6), 2.0)

	func _draw_city(r: Rect2) -> void:
		var pal := CityStyle.palette(item)
		var top: Color = pal.sky_top
		var low: Color = pal.sky_low
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([top, top, low, low]))
		draw_circle(r.position + r.size * Vector2(0.7, 0.55), r.size.x * 0.11, Pal.with_alpha(pal.sun, 0.9))
		var ink: Color = pal.ink
		var base := r.end.y
		var x0 := r.position.x
		var w := r.size.x
		var pts := PackedVector2Array([Vector2(x0, base)])
		var hs := [0.42, 0.55, 0.36, 0.6, 0.45, 0.5, 0.38]
		for i in hs.size():
			var xa := x0 + w * float(i) / hs.size()
			var xb := x0 + w * float(i + 1) / hs.size()
			var hy: float = base - r.size.y * float(hs[i]) * 0.55
			pts.append(Vector2(xa, hy))
			pts.append(Vector2((xa + xb) * 0.5, hy - 10.0))
			pts.append(Vector2(xb, hy))
		pts.append(Vector2(r.end.x, base))
		draw_colored_polygon(pts, ink)
		var cx := x0 + w * 0.3
		match item:
			"istanbul":
				draw_circle(Vector2(cx + 20, base - r.size.y * 0.42), 22, ink)
				draw_rect(Rect2(cx - 14, base - r.size.y * 0.86, 6, r.size.y * 0.6), ink)
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 15, base - r.size.y * 0.86), Vector2(cx - 11, base - r.size.y * 0.98), Vector2(cx - 7, base - r.size.y * 0.86)]), ink)
			"paris":
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 18, base - 20), Vector2(cx - 3, base - r.size.y * 0.92), Vector2(cx + 3, base - r.size.y * 0.92), Vector2(cx + 18, base - 20)]), ink)
			_:
				draw_rect(Rect2(cx - 8, base - r.size.y * 0.78, 16, r.size.y * 0.6), ink)
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 11, base - r.size.y * 0.78), Vector2(cx, base - r.size.y * 0.92), Vector2(cx + 11, base - r.size.y * 0.78)]), ink)
				draw_circle(Vector2(cx, base - r.size.y * 0.66), 4, Pal.with_alpha(pal.sun, 0.8))
		for i in 7:
			var wx := x0 + 14.0 + float(i * 37 % int(maxf(w - 28.0, 1.0)))
			draw_rect(Rect2(wx, base - 14.0 - float(i % 3) * 9.0, 4, 5), Pal.with_alpha(pal.lamp, 0.85))


## In-page purchase confirmation: honest price and remaining balance.
class ConfirmSheet:
	extends Control
	signal confirmed
	var _title: Label
	var _body: Label
	var _yes: SoftButton
	var _no: SoftButton
	var _panel: Control

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false
		_panel = CardPanel.new()
		add_child(_panel)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 30
		box.offset_right = -30
		box.offset_top = 52
		box.offset_bottom = -26
		_panel.add_child(box)
		_title = Typo.label("", Typo.heading(), 38, Pal.CREAM)
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_title)
		_body = Typo.label("", Typo.ui_regular(), 21, Pal.with_alpha(Pal.CREAM, 0.74))
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_body)
		_yes = SoftButton.new()
		_yes.custom_minimum_size = Vector2(0, 70)
		_yes.font_size = 25
		_yes.sound = "ui_confirm"
		_yes.pressed.connect(func() -> void:
			hide()
			confirmed.emit())
		box.add_child(_yes)
		_no = SoftButton.new()
		_no.kind = SoftButton.Kind.GHOST
		_no.custom_minimum_size = Vector2(0, 58)
		_no.font_size = 22
		_no.pressed.connect(hide)
		box.add_child(_no)
		resized.connect(_place)

	func ask(title: String, body: String, yes: String, no: String) -> void:
		_title.text = title
		_body.text = body
		_yes.text = yes
		_no.text = no
		show()
		_place()

	func _place() -> void:
		var w := minf(size.x - 48.0, 500.0)
		_panel.size = Vector2(w, 330)
		_panel.position = (size - _panel.size) * 0.5

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.DEEP_NAVY, 0.7))
