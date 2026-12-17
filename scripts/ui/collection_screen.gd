class_name CollectionScreen
extends ModalOverlay
## Full-screen collection on matte paper: a large preview card (the painted
## portrait for cats, the cat on a painted building for worlds, a close-up
## for wardrobe pieces), one full-width action, a card grid with Equipped /
## Owned / price states, a purchase confirmation and a small celebration.
## Everything here is cosmetic: no item changes physics, collision or timing.

const GROUPS := ["cat", "scarf", "city"]

var group := "city"
var current_item := ""
var _tabs: Dictionary = {}
var _preview: PreviewCard
var _cat_view: Cat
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
	row.add_theme_constant_override("separation", 4)
	content.add_child(row)
	for g: String in GROUPS:
		var tab := SoftButton.new()
		tab.paper = true
		tab.kind = SoftButton.Kind.CHIP
		tab.font_size = 22
		tab.custom_minimum_size = Vector2(0, 52)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void: _select_group(g))
		row.add_child(tab)
		_tabs[g] = tab

	_preview = PreviewCard.new()
	_preview.custom_minimum_size.y = 360
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_preview)
	_cat_view = Cat.new()
	_cat_view.set_state(Cat.State.RESTING)
	_cat_view.facing = 1.0
	_preview.add_child(_cat_view)
	_preview.cat = _cat_view
	_item_name = Typo.label("", Typo.display(760.0, 144.0, 0.0, 0.0), 54, UiDraw.PAPER_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_preview.add_child(_item_name)
	_item_note = Typo.label("", Typo.ui_regular(), 20, UiDraw.PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_item_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview.add_child(_item_note)
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.add_child(_burst)
	_preview.resized.connect(_layout_preview)

	_use = SoftButton.new()
	_use.paper = true
	_use.font_size = 25
	_use.custom_minimum_size = Vector2(0, 78)
	_use.sound = "ui_confirm"
	_use.pressed.connect(_on_use_pressed)
	content.add_child(_use)
	_status = Typo.label("", Typo.ui_medium(), 19, UiDraw.CLAY, HORIZONTAL_ALIGNMENT_LEFT)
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
	var sz := _preview.size
	_item_name.position = Vector2(28, sz.y - 128)
	_item_name.size = Vector2(sz.x * 0.62, 70)
	_item_note.position = Vector2(30, sz.y - 62)
	_item_note.size = Vector2(sz.x * 0.6, 40)
	_preview.queue_redraw()
	_burst.origin = _cat_view.position + Vector2(0, -60) if _cat_view.visible else sz * Vector2(0.68, 0.45)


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
	set_header(Loc.t("collection.tab." + group))
	for g: String in GROUPS:
		var tab: SoftButton = _tabs[g]
		tab.text = Loc.t("collection.tab." + g)
		tab.kind = SoftButton.Kind.CHIP_ON if group == g else SoftButton.Kind.CHIP
	_item_name.text = Loc.t("collection.item." + current_item)
	_item_name.add_theme_font_size_override("font_size", 40 if group == "scarf" else 54)
	var city := current_item if group == "city" else Collection.selected("city")
	_preview.set_item(group, current_item, city)
	_cat_view.visible = group != "cat"
	_cat_view.set_costume(current_item if group == "cat" else Collection.selected("cat"), current_item if group == "scarf" else Collection.selected("scarf"))
	_layout_preview()
	var selected := Collection.selected(group) == current_item
	var owned := Collection.ledger.has_item(group, current_item)
	var price := CollectionCatalog.price(group, current_item)
	_use.disabled = selected or not Collection.ledger.available or (not owned and Collection.balance() < price)
	_use.kind = SoftButton.Kind.SECONDARY if _use.disabled else SoftButton.Kind.PRIMARY
	_use.icon_name = "check" if selected else ""
	if selected:
		_use.text = Loc.t("collection.selected")
	elif owned:
		_use.text = Loc.t("collection.use")
	elif price > Collection.balance():
		_use.text = Loc.t("collection.need", [price - Collection.balance()])
	else:
		_use.text = Loc.t("collection.unlock", [price])
	if group == "city":
		_item_note.text = Loc.t("collection.city." + current_item)
	elif group == "cat" and Loc.has_key("collection.desc." + current_item):
		_item_note.text = Loc.t("collection.desc." + current_item)
	else:
		_item_note.text = Loc.t("collection.cosmetic")
	_status.visible = not _status.text.is_empty()
	for card in _cards:
		card.owned = Collection.ledger.has_item(group, card.item)
		card.selected = Collection.selected(group) == card.item
		card.focused = card.item == current_item
		card.price = CollectionCatalog.price(group, card.item)
		card.caption = Loc.t("collection.item." + card.item)
		card.state_text = Loc.t("collection.selected") if card.selected else (Loc.t("collection.owned") if card.owned else Loc.t("collection.price", [card.price]))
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
		draw_arc(origin, 30.0 + 120.0 * k, 0.0, TAU, 40, Pal.with_alpha(UiDraw.CLAY, 0.5 * fade), 3.0 * fade + 0.5, true)
		for i in 14:
			var a := TAU * float(i) / 14.0 + 0.3
			var r := 26.0 + 150.0 * (1.0 - pow(1.0 - k, 2.0)) * (0.7 + 0.3 * float(i % 3) / 2.0)
			var p := origin + Vector2(cos(a), sin(a) * 0.8) * r + Vector2(0, 60.0 * k * k)
			if i % 3 == 0:
				UiDraw.coin(self, p, 7.0 * fade + 2.0)
			else:
				UiDraw.sparkle(self, p, 9.0 * fade + 1.0, Pal.with_alpha(UiDraw.CLAY if i % 2 else UiDraw.COIN_DOT, fade))


## The big sand card at the top: the painted portrait for cats, the cat on
## a painted building of the city for worlds, a close-up for wardrobe.
class PreviewCard:
	extends Control
	var cat: Cat
	var _group := "cat"
	var _item := ""
	var _city := ""

	func set_item(group_id: String, item: String, city: String) -> void:
		_group = group_id
		_item = item
		_city = city
		queue_redraw()

	func _draw() -> void:
		UiDraw.round_rect(self, Rect2(Vector2.ZERO, size), 28, UiDraw.PAPER_CARD)
		match _group:
			"cat":
				var frame: Dictionary = CatArt.CATS.get(_item, {}).get("frames", {}).get("portrait", {})
				if not frame.is_empty():
					var tex: Texture2D = ArtBuilding.tex(str(frame.path))
					var h := size.y - 24.0
					var s := h / float(tex.get_height())
					var w := float(tex.get_width()) * s
					draw_texture_rect(tex, Rect2(Vector2(size.x - w - 8.0, 14.0), Vector2(w, h)), false)
			"city":
				var at := CollectionCards.draw_building(self, _city, Rect2(size.x * 0.42, 12.0, size.x * 0.56, size.y - 24.0))
				if cat != null:
					cat.position = at.roof
					cat.scale = Vector2.ONE * at.scale * 0.62
			_:
				if cat != null:
					cat.position = Vector2(size.x * 0.74, size.y * 0.8)
					cat.scale = Vector2.ONE * 2.3


## One collectible: picture, name and its state (Equipped, Owned or price).
class ItemCard:
	extends BaseButton
	var group := "cat"
	var item := ""
	var caption := ""
	var state_text := ""
	var owned := false
	var selected := false
	var focused := false
	var price := 0
	var _cat: Cat

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 236)
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if group == "scarf":
			_cat = Cat.new()
			# Wardrobe cards zoom in so small accessories read clearly.
			_cat.scale = Vector2.ONE * 1.45
			_cat.facing = 1.0
			_cat.set_state(Cat.State.RESTING)
			add_child(_cat)
		resized.connect(_place)
		refresh()

	func _place() -> void:
		if _cat != null:
			_cat.position = Vector2(size.x * 0.5 + 6.0, size.y - 96.0)

	func refresh() -> void:
		if _cat != null:
			_cat.set_costume(Collection.selected("cat"), item)
		_place()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r.grow(-1.0), 22, UiDraw.PAPER_CARD)
		var pic := Rect2(10, 8, size.x - 20, size.y - 92)
		match group:
			"cat":
				var frame: Dictionary = CatArt.CATS.get(item, {}).get("frames", {}).get("portrait", {})
				if not frame.is_empty():
					var tex: Texture2D = ArtBuilding.tex(str(frame.path))
					var s := minf(pic.size.x / float(tex.get_width()), pic.size.y / float(tex.get_height()))
					var sz := Vector2(tex.get_width(), tex.get_height()) * s
					draw_texture_rect(tex, Rect2(pic.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 1.0 if owned else 0.82))
			"city":
				CollectionCards.draw_building(self, item, pic)
		var f := Typo.ui_semibold()
		draw_string(f, Vector2(18, size.y - 50), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 21, UiDraw.PAPER_INK)
		var fr := Typo.ui_regular()
		var col := UiDraw.CLAY if selected else UiDraw.PAPER_MUTED
		draw_string(fr, Vector2(18, size.y - 20), state_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 18, col)
		if not owned:
			UiDraw.icon(self, "lock", Vector2(size.x - 26, 26), 18, UiDraw.PAPER_MUTED, 2.0)
		if focused or has_focus():
			UiDraw.round_rect(self, r.grow(-2.0), 22, Color(0, 0, 0, 0), UiDraw.CLAY, 2)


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
		_title = Typo.label("", Typo.display(760.0, 144.0, 0.0, 0.0), 40, UiDraw.PAPER_INK)
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_title)
		_body = Typo.label("", Typo.ui_regular(), 21, UiDraw.PAPER_MUTED)
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_body)
		_yes = SoftButton.new()
		_yes.paper = true
		_yes.custom_minimum_size = Vector2(0, 70)
		_yes.font_size = 25
		_yes.sound = "ui_confirm"
		_yes.pressed.connect(func() -> void:
			hide()
			confirmed.emit())
		box.add_child(_yes)
		_no = SoftButton.new()
		_no.paper = true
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiDraw.PAPER_INK, 0.45))


## Shared drawing for world pictures: one painted building of the city,
## fitted into a rect; returns where its flat roof centre lands.
class CollectionCards:
	static func draw_building(ci: CanvasItem, city: String, r: Rect2) -> Dictionary:
		var names := ArtBuilding.names_for(city)
		if names.is_empty():
			return {"roof": r.get_center(), "scale": 1.0}
		var c := ArtBuilding.calibration(names[0], false)
		var img: Vector2 = c.size
		var s := minf(r.size.x / img.x, r.size.y / img.y)
		var origin := r.position + (r.size - img * s) * 0.5
		ci.draw_texture_rect(ArtBuilding.texture(names[0]), Rect2(origin, img * s), false)
		var roof: Vector2 = (c.top + c.right + c.front + c.left) * 0.25
		return {"roof": origin + roof * s + Vector2(0, 4.0 * s), "scale": s}
