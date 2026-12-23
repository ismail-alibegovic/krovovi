class_name JourneyScreen
extends FullScreenPage
## The Journey: a full-screen illustrated travel atlas for Sarajevo, Istanbul,
## and Paris with an anchored responsive safe-area header, non-clipping chapter
## tabs, smooth scrolling with position restoration, and a collapsible level
## detail sheet keeping the atlas usable on every phone width.

signal play_level(level_id: String)
signal classic_pressed
signal bonus_pressed
signal journal_pressed
signal v2_pressed

const PAPER := Color("141e30")
const SHEET := Color("1a263b")
const ROMAN := ["I", "II", "III", "IV", "V"]

var city := "sarajevo"
var selected_number := 1
var sheet_collapsed := false

var _back_btn: SoftButton
var _journal_btn: SoftButton
var _v2_btn: SoftButton
var _heading: Label
var _subheading: Label
var _total: Label
var _total_star: JourneyWidgets.StarIcon
var _city_tabs: Array[SoftButton] = []
var _scroll: ScrollContainer
var _map: JourneyMap
var _coming: Label

var _sheet: Control
var _sheet_box: VBoxContainer
var _sheet_details: VBoxContainer
var _collapse_btn: SoftButton
var _caption: Label
var _title: Label
var _story: Label
var _rows: Array[JourneyWidgets.ObjectiveRow] = []
var _best: Label
var _locked_note: Label
var _play_btn: SoftButton
var _classic_btn: SoftButton
var _bonus_btn: SoftButton
var _bonus_note: Label

var _sheet_pop := 1.0
var _scroll_goal_frames := 0
var _scroll_memory: Dictionary = {}


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "MapScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_map = JourneyMap.new()
	_map.name = "JourneyMap"
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.level_selected.connect(_on_level_selected)
	_scroll.add_child(_map)

	_back_btn = _icon_button("Back", "back", close)
	_journal_btn = _icon_button("Journal", "journal", func() -> void: journal_pressed.emit())
	_heading = Typo.label("", Typo.heading(), 36, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_heading)
	_subheading = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 2.2), 15, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	_subheading.clip_text = true
	add_child(_subheading)
	_total_star = JourneyWidgets.StarIcon.new(22.0)
	_total_star.earned = true
	add_child(_total_star)
	_total = Typo.label("", Typo.ui_semibold(), 22, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_total)

	for id: String in JourneyCatalog.CITY_ORDER:
		var tab := SoftButton.new()
		tab.name = "City_" + id
		tab.custom_minimum_size = Vector2(0, 48)
		tab.font_size = 19
		tab.corner_radius_override = 18
		tab.kind = SoftButton.Kind.SUBTLE
		tab.pressed.connect(func() -> void: _select_city(id))
		add_child(tab)
		_city_tabs.append(tab)

	_coming = Typo.label("", Typo.display(460.0, 30.0, 80.0, 0.0), 20, Pal.with_alpha(UiTokens.INK_IVORY, 0.62))
	_map.add_child(_coming)

	# --- Responsive collapsible level detail sheet -------------------------
	_sheet = Control.new()
	_sheet.name = "LevelSheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.draw.connect(_draw_sheet)
	_sheet.gui_input.connect(_on_sheet_input)
	add_child(_sheet)

	_sheet_box = VBoxContainer.new()
	_sheet_box.add_theme_constant_override("separation", 5)
	_sheet.add_child(_sheet_box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	_sheet_box.add_child(top_row)
	var title_stack := VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", 1)
	top_row.add_child(title_stack)

	_caption = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 2.2), 15, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
	title_stack.add_child(_caption)
	_title = Typo.label("", Typo.heading_soft(), 32, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_title)

	_collapse_btn = SoftButton.new()
	_collapse_btn.name = "CollapseSheet"
	_collapse_btn.kind = SoftButton.Kind.ICON
	_collapse_btn.icon_name = "chevron_down"
	_collapse_btn.custom_minimum_size = Vector2(46, 46)
	_collapse_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_collapse_btn.pressed.connect(_toggle_sheet)
	top_row.add_child(_collapse_btn)

	_sheet_details = VBoxContainer.new()
	_sheet_details.add_theme_constant_override("separation", 5)
	_sheet_box.add_child(_sheet_details)

	_story = Typo.label("", Typo.ui_regular(), 19, Pal.with_alpha(UiTokens.INK_IVORY, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_details.add_child(_story)

	for i in 3:
		var row := JourneyWidgets.ObjectiveRow.new()
		_sheet_details.add_child(row)
		_rows.append(row)

	_best = Typo.label("", Typo.ui_medium(), 17, Pal.with_alpha(UiTokens.INK_SECONDARY, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_sheet_details.add_child(_best)

	_locked_note = Typo.label("", Typo.ui_medium(), 18, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
	_locked_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_box.add_child(_locked_note)

	_play_btn = SoftButton.new()
	_play_btn.name = "Play"
	_play_btn.font_size = 27
	_play_btn.corner_radius_override = 22
	_play_btn.sound = "ui_confirm"
	_play_btn.custom_minimum_size = Vector2(0, 80)
	_play_btn.pressed.connect(func() -> void: _handle("play"))
	_sheet_box.add_child(_play_btn)

	var classic_row := HBoxContainer.new()
	classic_row.add_theme_constant_override("separation", 8)
	_sheet_details.add_child(classic_row)
	_classic_btn = _row_button("Classic", "classic")
	classic_row.add_child(_classic_btn)
	_bonus_btn = _row_button("BonusRoute", "bonus")
	classic_row.add_child(_bonus_btn)
	_v2_btn = _row_button("V2Chapter", "v2")
	_v2_btn.kind = SoftButton.Kind.ON
	classic_row.add_child(_v2_btn)

	_bonus_note = Typo.label("", Typo.ui_regular(), 15, Pal.with_alpha(UiTokens.INK_MUTED, 0.90))
	_sheet_details.add_child(_bonus_note)
	_sheet_box.minimum_size_changed.connect(_layout)


func _icon_button(node_name: String, icon: String, cb: Callable) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.ICON
	b.icon_name = icon
	b.custom_minimum_size = Vector2(64, 64)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _row_button(node_name: String, action_name: String) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.SUBTLE
	b.font_size = 19
	b.corner_radius_override = 16
	b.custom_minimum_size = Vector2(0, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _handle(action_name))
	return b


func _toggle_sheet() -> void:
	sheet_collapsed = not sheet_collapsed
	_sheet_details.visible = not sheet_collapsed
	_collapse_btn.icon_name = "chevron_up" if sheet_collapsed else "chevron_down"
	_collapse_btn.tooltip_text = Loc.t("journey.expand_details" if sheet_collapsed else "journey.collapse_details")
	_layout()


func _on_sheet_input(event: InputEvent) -> void:
	var tap := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap = true
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
		pos = (event as InputEventScreenTouch).position
	if tap and pos.y <= 34.0:
		_toggle_sheet()
		accept_event()


func _layout() -> void:
	if _scroll == null or size.x < 10.0:
		return
	var w := size.x
	var margin := clampf(w * 0.045, 18.0, 56.0)
	var content_w := minf(w - margin * 2.0, 640.0)
	var left := (w - content_w) * 0.5
	var top := maxf(20.0, safe_top - 8.0)

	_back_btn.position = Vector2(left - 4.0, top)
	_back_btn.size = Vector2(64, 64)
	_journal_btn.position = Vector2(left + content_w - 60.0, top)
	_journal_btn.size = Vector2(64, 64)

	var total_w := _total.get_minimum_size().x
	_total.position = Vector2(_journal_btn.position.x - 14.0 - total_w, top + 12.0)
	_total.size = Vector2(total_w, 40)
	_total_star.position = Vector2(_total.position.x - 28.0, top + 21.0)
	_total_star.size = Vector2(22, 22)

	var head_x := _back_btn.position.x + 70.0
	var head_w := maxf(120.0, _total_star.position.x - head_x - 8.0)
	_heading.position = Vector2(head_x, top - 2.0)
	_heading.size = Vector2(head_w, 42)
	_subheading.position = Vector2(head_x + 2.0, top + 40.0)
	_subheading.size = Vector2(maxf(head_w, content_w - 160.0), 22)

	# Responsive city chapter tabs (never clip or run offscreen).
	var tabs_y := top + 74.0
	var tab_gap := 8.0
	var tab_w := (content_w - tab_gap * float(_city_tabs.size() - 1)) / float(_city_tabs.size())
	var tab_fs := 16 if tab_w < 130.0 else 19
	for i in _city_tabs.size():
		_city_tabs[i].font_size = tab_fs
		_city_tabs[i].position = Vector2(left + (tab_w + tab_gap) * float(i), tabs_y)
		_city_tabs[i].size = Vector2(tab_w, 48)

	# Bottom sheet sized tightly to its content.
	var pad := 22.0
	_sheet_box.position = Vector2(left, pad + 10.0)
	_sheet_box.size = Vector2(content_w, 0)
	var box_h := _sheet_box.get_combined_minimum_size().y
	var sheet_h := box_h + pad + 10.0 + maxf(safe_bottom - 6.0, 14.0)
	var pop_shift := 0.0 if UiTokens.reduced_motion() else (1.0 - _sheet_pop) * 24.0
	_sheet.position = Vector2(0, size.y - sheet_h + pop_shift)
	_sheet.size = Vector2(w, sheet_h + 36.0)
	_sheet_box.size = Vector2(content_w, box_h)

	var map_top := tabs_y + 56.0
	_scroll.position = Vector2(0, map_top)
	_scroll.size = Vector2(w, maxf(140.0, size.y - sheet_h - map_top + 24.0))
	_map.custom_minimum_size = Vector2(w, maxf(_map.content_height(), _scroll.size.y))
	_coming.size = Vector2(w, 30)
	var last := _map.node_position(maxi(_map.nodes.size() - 1, 0))
	_coming.position = Vector2(0, last.y - JourneyMap.SPACING * 0.95)
	queue_redraw()
	_sheet.queue_redraw()


func _draw() -> void:
	var th := UiTokens.city_theme(city)
	draw_rect(Rect2(Vector2.ZERO, size), th.paper_top)
	# Subtle bottom border separating anchored header from scrolling atlas.
	if _scroll != null:
		draw_line(Vector2(0, _scroll.position.y - 1.0), Vector2(size.x, _scroll.position.y - 1.0), Pal.with_alpha(th.accent, 0.22), 1.5)


func _draw_sheet() -> void:
	var th := UiTokens.city_theme(city)
	var r := Rect2(Vector2.ZERO, _sheet.size)
	UiDraw.soft_shadow(_sheet, Rect2(0, 6, r.size.x, 60), UiTokens.RAD_SHEET, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72), 20.0, 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.with_alpha(th.sheet, 0.98)
	sb.corner_radius_top_left = UiTokens.RAD_SHEET
	sb.corner_radius_top_right = UiTokens.RAD_SHEET
	sb.corner_detail = 12
	sb.border_color = Pal.with_alpha(th.accent, 0.26)
	sb.border_width_top = 1
	sb.anti_aliasing = true
	_sheet.draw_style_box(sb, r)
	var c := Vector2(r.size.x * 0.5, 13.0)
	UiDraw.round_rect(_sheet, Rect2(c.x - 24.0, c.y - 2.5, 48.0, 5.0), 3, Pal.with_alpha(UiTokens.INK_IVORY, 0.26))


func _animate(delta: float) -> void:
	if _scroll_goal_frames > 0:
		_scroll_goal_frames -= 1
		_apply_scroll_goal()
	if _sheet_pop < 1.0:
		_sheet_pop = 1.0 if UiTokens.reduced_motion() else minf(1.0, _sheet_pop + delta * 6.5)
		_sheet.modulate.a = 0.5 + 0.5 * _sheet_pop
		_layout()


func show_screen() -> void:
	get_viewport().gui_release_focus()
	sheet_collapsed = false
	_sheet_details.visible = true
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	if ch != null and JourneyBook.chapter_cleared(journey, ch):
		var next_id := JourneyCatalog.next_city(city)
		while next_id != "":
			var next_ch := JourneyCatalog.chapter(next_id)
			if next_ch != null and JourneyBook.is_chapter_open(journey, next_ch):
				city = next_id
				ch = next_ch
				break
			next_id = JourneyCatalog.next_city(next_id)
	var current := JourneyBook.current_level(journey, ch)
	selected_number = current.number if current != null else 1
	open()
	_map.play_reveal()
	_scroll_to_selected()


func _scroll_to_selected() -> void:
	_scroll_goal_frames = 12


func _apply_scroll_goal() -> void:
	if _map.nodes.is_empty():
		return
	var p := _map.node_position(clampi(selected_number - 1, 0, _map.nodes.size() - 1))
	_scroll.scroll_vertical = int(maxf(0.0, p.y - _scroll.size.y * 0.5))


func selected_level() -> JourneyLevel:
	var ch := JourneyCatalog.chapter(city)
	return ch.level_at(selected_number) if ch != null else null


func _select_city(id: String) -> void:
	if not JourneyCatalog.has_chapter(id):
		return
	_scroll_memory[city] = _scroll.scroll_vertical
	city = id
	var ch := JourneyCatalog.chapter(city)
	var current := JourneyBook.current_level(Collection.journey(), ch)
	selected_number = current.number if current != null else 1
	refresh_texts()
	if _scroll_memory.has(city):
		_scroll.scroll_vertical = int(_scroll_memory[city])
		_scroll_goal_frames = 0
	else:
		_scroll_to_selected()


func _on_level_selected(number: int) -> void:
	if number != selected_number:
		_sheet_pop = 0.0
	selected_number = number
	refresh_texts()
	# Only adjust scroll if the tapped node is actually outside the visible band.
	var p := _map.node_position(clampi(number - 1, 0, maxi(_map.nodes.size() - 1, 0)))
	var view_top := float(_scroll.scroll_vertical)
	if p.y - 72.0 < view_top or p.y + 96.0 > view_top + _scroll.size.y:
		_scroll_to_selected()


func _handle(id: String) -> void:
	match id:
		"play":
			var level := selected_level()
			if level != null and JourneyBook.is_unlocked(Collection.journey(), level, Collection.has_all_chapters_pass()):
				play_level.emit(String(level.id))
		"classic":
			classic_pressed.emit()
		"bonus":
			if Save.bonus_unlocked():
				bonus_pressed.emit()
		"v2":
			v2_pressed.emit()


func refresh_texts() -> void:
	if _heading == null:
		return
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	var all_pass := Collection.has_all_chapters_pass()
	_heading.text = Loc.t("journey.heading")
	var chapter_index := clampi(JourneyCatalog.CITY_ORDER.find(city), 0, ROMAN.size() - 1)
	_subheading.text = Loc.t("journey.map_subtitle", [ROMAN[chapter_index], Loc.t("journey.chapter." + city)]).to_upper()
	_total.text = "%d / %d" % [JourneyBook.chapter_stars(journey, ch), ch.max_stars() if ch != null else 0]
	_back_btn.tooltip_text = Loc.t("journey.back")
	_journal_btn.tooltip_text = Loc.t("journey.journal")
	_collapse_btn.icon_name = "chevron_up" if sheet_collapsed else "chevron_down"
	_collapse_btn.tooltip_text = Loc.t("journey.expand_details" if sheet_collapsed else "journey.collapse_details")

	for i in JourneyCatalog.CITY_ORDER.size():
		var id: String = JourneyCatalog.CITY_ORDER[i]
		var tab := _city_tabs[i]
		var playable := JourneyCatalog.has_chapter(id)
		var tch := JourneyCatalog.chapter(id)
		var ch_open := tch != null and JourneyBook.is_chapter_open(journey, tch, all_pass)
		tab.text = Loc.t("journey.chapter." + id)
		tab.lead_icon = "" if ch_open else "lock"
		tab.tooltip_text = "" if playable else "%s · %s" % [Loc.t("journey.chapter." + id), Loc.t("journey.city_soon")]
		tab.disabled = not playable
		tab.kind = SoftButton.Kind.ON if id == city else SoftButton.Kind.SUBTLE
		tab.queue_redraw()

	var current := JourneyBook.current_level(journey, ch)
	var nodes: Array[Dictionary] = []
	if ch != null:
		for level in ch.levels:
			var level_id := String(level.id)
			nodes.append({
				"number": level.number,
				"title": level.title(),
				"unlocked": JourneyBook.is_unlocked(journey, level, all_pass),
				"cleared": JourneyBook.is_cleared(journey, level_id),
				"stars": JourneyBook.stars(journey, level_id),
				"current": level == current and not JourneyBook.is_cleared(journey, level_id),
				"milestone": level.milestone,
				"landmark": level.atmosphere.landmark if level.atmosphere != null else 0,
			})
	var remaining := JourneyChapter.SLOTS - (ch.level_count() if ch != null else 0)
	_map.cat_texture = JourneyArt.cat_pose(Collection.selected("cat"), "idle")
	_map.set_nodes(nodes, selected_number, remaining, city)
	_coming.text = Loc.t("journey.coming", [remaining]) if remaining > 0 else ""
	_coming.visible = remaining > 0

	var level := selected_level()
	if level != null:
		var level_id := String(level.id)
		var unlocked := JourneyBook.is_unlocked(journey, level, all_pass)
		var cleared := JourneyBook.is_cleared(journey, level_id)
		var mask := JourneyBook.star_mask(journey, level_id)
		_caption.text = Loc.t("journey.milestone_caption" if level.milestone else "journey.level_caption", [level.number]).to_upper()
		_title.text = level.title()
		_story.text = level.story()
		for i in _rows.size():
			var objective: JourneyObjective = level.objectives[i] if i < level.objectives.size() else null
			_rows[i].visible = objective != null
			if objective != null:
				_rows[i].set_objective(objective.describe(), (mask & (1 << i)) != 0)
		var best := int(JourneyBook.entry(journey, level_id).best)
		_best.text = Loc.t("journey.best", [best])
		_best.visible = best > 0
		var before_city := JourneyCatalog.previous_city(city)
		if level.number <= 1 and before_city != "" and not JourneyBook.is_chapter_open(journey, ch, all_pass):
			_locked_note.text = Loc.t("journey.chapter_locked", [Loc.t("journey.chapter." + before_city)])
		else:
			_locked_note.text = Loc.t("journey.locked", [maxi(level.number - 1, 1)])
		_locked_note.visible = not unlocked
		if unlocked:
			_play_btn.text = Loc.t("journey.replay") if cleared else Loc.t("journey.play_level", [level.number])
		else:
			_play_btn.text = Loc.t("collection.locked")
		_play_btn.lead_icon = ("refresh" if cleared else "play") if unlocked else "lock"
		_play_btn.disabled = not unlocked
		_play_btn.kind = SoftButton.Kind.PRIMARY if unlocked else SoftButton.Kind.SUBTLE
		_play_btn.tooltip_text = level.title()

	_classic_btn.text = Loc.t("journey.classic_route")
	_classic_btn.tooltip_text = Loc.t("a11y.play")
	var bonus_open := Save.bonus_unlocked()
	_bonus_btn.disabled = not bonus_open
	_bonus_btn.lead_icon = "" if bonus_open else "lock"
	_bonus_btn.text = Loc.t("menu.bonus")
	_bonus_btn.tooltip_text = Loc.t("menu.bonus" if bonus_open else "menu.bonus_requirement")
	_bonus_note.text = Loc.t("menu.bonus_record", [Save.best_score("bonus")]) if bonus_open else Loc.t("menu.bonus_requirement")
	if _v2_btn != null:
		_v2_btn.text = Loc.t("v2.journey_btn")
		_v2_btn.tooltip_text = Loc.t("v2.chapter.title")
	_layout()
