class_name ModalOverlay
extends Control
## Base class for the centred game cards (pause, game over, route complete).
## Subclasses fill [member content] in _build_content() and listen to [signal action].

signal action(action_name: String)

var card: CardPanel
var content: VBoxContainer

var _max_width := 560.0
var _pad_x := 38.0
var _pad_top := 46.0
var _pad_bottom := 34.0
var _accent := Pal.AMBER
var _y_offset := 0.0

var _dim := 0.0
var _dim_target := 0.0
var _appear := 0.0
var _appear_target := 0.0
var _wrap_labels: Array[Label] = []
var _is_open := false
var _layout_queued := false
## Full-screen pages (Settings, Collection, Challenges) cover the whole screen
## below the safe area instead of floating as a centred card.
var _fullscreen := false
var safe_top := 52.0
var safe_bottom := 36.0
var _header_title: Label
var _header_coins: CoinChip


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_shell()
	_build_content()
	resized.connect(_queue_layout)
	content.minimum_size_changed.connect(_queue_layout)


func _build_shell() -> void:
	card = CardPanel.new()
	card.accent = _accent
	card.flat = _fullscreen
	add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)


## Override in subclasses.
func _build_content() -> void:
	pass


## Override to refresh localized strings before showing.
func refresh_texts() -> void:
	pass


func open() -> void:
	refresh_texts()
	_is_open = true
	_dim_target = 1.0
	_appear_target = 1.0
	visible = true
	modulate = Color(1, 1, 1, 1)
	_layout_card()
	_queue_layout()


func close() -> void:
	_is_open = false
	_dim_target = 0.0
	_appear_target = 0.0
	_release_focus()


func close_immediately() -> void:
	# Release keyboard focus *before* hiding: hiding a focused button would hand
	# focus to the next control (the HUD pause button) and activate it.
	_release_focus()
	_is_open = false
	_dim_target = 0.0
	_appear_target = 0.0
	_dim = 0.0
	_appear = 0.0
	visible = false


func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	_finalize_layout.call_deferred()


func _finalize_layout() -> void:
	_layout_queued = false
	_layout_card()


func is_open() -> bool:
	return _is_open


func _release_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func _process(delta: float) -> void:
	if not visible:
		return
	_dim = move_toward(_dim, _dim_target, delta * 5.5)
	_appear = move_toward(_appear, _appear_target, delta * 5.0)
	if _appear_target <= 0.0 and _appear <= 0.001 and _dim <= 0.001:
		visible = false
		return
	queue_redraw()
	if card != null:
		var e := 1.0 - pow(1.0 - _appear, 3.0)
		card.modulate.a = clampf(_appear * 1.25, 0.0, 1.0)
		if _fullscreen:
			card.position.y = (1.0 - e) * 44.0
		else:
			card.pivot_offset = card.size * 0.5
			card.scale = Vector2.ONE * lerpf(0.9, 1.0, e)


func _draw() -> void:
	var col := Pal.DEEP_NAVY
	if _fullscreen:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiDraw.PAPER, _dim))
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(col.r, col.g, col.b, 0.6 * _dim))
	# Soft vignette at the top and bottom for depth.
	var edge := Color(0.02, 0.03, 0.06, 0.35 * _dim)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y * 0.22), Vector2(0, size.y * 0.22)]),
		PackedColorArray([edge, edge, Color(edge.r, edge.g, edge.b, 0.0), Color(edge.r, edge.g, edge.b, 0.0)]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.8), Vector2(size.x, size.y * 0.8), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(edge.r, edge.g, edge.b, 0.0), Color(edge.r, edge.g, edge.b, 0.0), edge, edge]))


func _layout_card() -> void:
	if card == null or content == null or size.x < 10.0:
		return
	if _fullscreen:
		var cw := minf(size.x - _pad_x * 2.0, _max_width)
		for l in _wrap_labels:
			if is_instance_valid(l):
				l.custom_minimum_size.x = cw - 4.0
		card.position.x = 0.0
		card.size = size
		content.position = Vector2((size.x - cw) * 0.5, safe_top + 6.0)
		content.size = Vector2(cw, size.y - safe_top - safe_bottom - 12.0)
		return
	var w := minf(size.x - 44.0, _max_width)
	for l in _wrap_labels:
		if is_instance_valid(l):
			l.custom_minimum_size.x = w - _pad_x * 2.0 - 4.0
	content.position = Vector2(_pad_x, _pad_top)
	content.size = Vector2(w - _pad_x * 2.0, 0.0)
	# Autowrapped labels only report their real height once their width is set,
	# so the height is measured after the widths above and re-measured on the
	# next idle frame (see _queue_layout).
	var h := content.get_combined_minimum_size().y
	card.size = Vector2(w, h + _pad_top + _pad_bottom)
	card.position = Vector2((size.x - w) * 0.5, maxf(20.0, (size.y - card.size.y) * 0.5 + _y_offset))
	content.size = Vector2(w - _pad_x * 2.0, h)


# ---------------------------------------------------------------------------
# Content helpers
# ---------------------------------------------------------------------------
func add_spacer(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(c)


func add_title(text: String, font_size: int = 58, col: Color = UiDraw.PAPER_INK) -> Label:
	var l := Typo.label(text, Typo.heading(), font_size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -6)
	_wrap_labels.append(l)
	content.add_child(l)
	return l


func add_subtitle(text: String, font_size: int = 24, col: Color = UiDraw.PAPER_MUTED) -> Label:
	var l := Typo.label(text, Typo.ui_regular(), font_size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_labels.append(l)
	content.add_child(l)
	return l


func add_caption(text: String, font_size: int = 19, col: Color = UiDraw.CLAY) -> Label:
	var l := Typo.label(text, Typo.ui_medium(), font_size, col)
	content.add_child(l)
	return l


func add_big_number(text: String, font_size: int = 92, col: Color = UiDraw.PAPER_INK) -> Label:
	var l := Typo.label(text, Typo.ui_semibold(), font_size, col)
	content.add_child(l)
	return l


func add_button(text: String, kind: SoftButton.Kind, action_name: String, height: float = 82.0, font_size: int = 29, sound: String = "ui_click") -> SoftButton:
	var b := SoftButton.new()
	b.paper = true
	b.text = text
	b.kind = kind
	b.font_size = font_size
	b.sound = sound
	b.custom_minimum_size = Vector2(120, height)
	b.pressed.connect(func() -> void: _on_action(action_name))
	content.add_child(b)
	return b


## Puts already-added buttons side by side in one row (secondary actions).
func pair_buttons(buttons: Array, height: float = 66.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for b: SoftButton in buttons:
		content.remove_child(b)
		row.add_child(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = height
	return row


func add_separator(strength: float = 0.14) -> void:
	var line := ColorRect.new()
	line.color = Color(UiDraw.PAPER_LINE, minf(1.0, strength * 7.0))
	line.custom_minimum_size = Vector2(0, 1.5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", 30)
	wrap.add_theme_constant_override("margin_right", 30)
	wrap.add_theme_constant_override("margin_top", 4)
	wrap.add_theme_constant_override("margin_bottom", 4)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(line)
	content.add_child(wrap)


## Page header for full-screen pages: Back, title and the coin balance.
func add_header(back_action: String = "close") -> SoftButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 72
	content.add_child(row)
	var back := SoftButton.new()
	back.paper = true
	back.kind = SoftButton.Kind.ICON
	back.icon_name = "back"
	back.custom_minimum_size = Vector2(60, 60)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: _on_action(back_action))
	row.add_child(back)
	_header_title = Typo.label("", Typo.display(760.0, 144.0, 0.0, 0.0), 52, UiDraw.PAPER_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_header_title)
	_header_coins = CoinChip.new()
	_header_coins.paper = true
	_header_coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_header_coins)
	return back


func set_header(title: String) -> void:
	if _header_title != null:
		_header_title.text = title
	if _header_coins != null:
		_header_coins.value = Collection.balance()


## Small spaced caption above a group of controls on a page.
func add_section(text: String = "") -> Label:
	var l := Typo.label(text, Typo.with_spacing(Typo.ui_semibold(), 2.0), 17, UiDraw.PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	content.add_child(l)
	return l


func _on_action(action_name: String) -> void:
	action.emit(action_name)
	queue_redraw()


## Adds a soft inset panel inside the content column; returns its VBox.
func add_inset(color: Color = UiDraw.PAPER_CARD) -> VBoxContainer:
	var holder := SoftInset.new()
	holder.tint = color
	content.add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 22
	box.offset_right = -22
	box.offset_top = 14
	box.offset_bottom = -14
	holder.add_child(box)
	box.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size.y = box.get_combined_minimum_size().y + 28.0)
	holder.custom_minimum_size.y = 40.0
	holder.tree_entered.connect(func() -> void:
		holder.custom_minimum_size.y = box.get_combined_minimum_size().y + 28.0)
	return box


class SoftInset:
	extends Control
	var tint := Color(0, 0, 0, 0.16)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		UiDraw.round_rect(self, Rect2(Vector2.ZERO, size), 24, tint)
