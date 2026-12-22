class_name JourneyScreen
extends FullScreenPage
## The Journey: a full-screen illustrated travel map for the selected city.
## A slim header (back, title, stars, journal), the city chapters, the
## scrollable map with the winding route, and a bottom sheet with the
## selected level's story, its three star objectives and Play. Classic and
## Bonus, the original handcrafted routes, live at the foot of the sheet
## with their own records.

signal play_level(level_id: String)
signal classic_pressed
signal bonus_pressed
signal journal_pressed

const PAPER := Color("141d34")
const SHEET := Color("1b2742")
const ROMAN := ["I", "II", "III", "IV", "V"]

var city := "sarajevo"
var selected_number := 1

var _back_btn: SoftButton
var _journal_btn: SoftButton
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
	_heading = Typo.label("", Typo.heading(), 40, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_heading)
	_subheading = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 3.0), 17, Pal.with_alpha(Pal.AMBER, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_subheading)
	_total_star = JourneyWidgets.StarIcon.new(24.0)
	_total_star.earned = true
	add_child(_total_star)
	_total = Typo.label("", Typo.ui_semibold(), 24, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_total)
	for id: String in JourneyCatalog.CITY_ORDER:
		var tab := SoftButton.new()
		tab.name = "City_" + id
		tab.font_size = 21
		tab.kind = SoftButton.Kind.GHOST
		tab.pressed.connect(func() -> void: _select_city(id))
		add_child(tab)
		_city_tabs.append(tab)
	_coming = Typo.label("", Typo.display(460.0, 30.0, 80.0, 0.0), 21, Pal.with_alpha(Pal.CREAM, 0.62))
	_map.add_child(_coming)

	_sheet = Control.new()
	_sheet.name = "LevelSheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	_sheet_box = VBoxContainer.new()
	_sheet_box.add_theme_constant_override("separation", 6)
	_sheet.add_child(_sheet_box)
	_caption = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 2.5), 17, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_sheet_box.add_child(_caption)
	_title = Typo.label("", Typo.heading_soft(), 40, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_box.add_child(_title)
	_story = Typo.label("", Typo.ui_regular(), 21, Pal.with_alpha(Pal.CREAM, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_box.add_child(_story)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	_sheet_box.add_child(gap)
	for i in 3:
		var row := JourneyWidgets.ObjectiveRow.new()
		_sheet_box.add_child(row)
		_rows.append(row)
	_best = Typo.label("", Typo.ui_medium(), 19, Pal.with_alpha(Pal.CREAM, 0.66), HORIZONTAL_ALIGNMENT_LEFT)
	_sheet_box.add_child(_best)
	_locked_note = Typo.label("", Typo.ui_medium(), 20, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_locked_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_box.add_child(_locked_note)
	_play_btn = SoftButton.new()
	_play_btn.name = "Play"
	_play_btn.font_size = 30
	_play_btn.sound = "ui_confirm"
	_play_btn.custom_minimum_size = Vector2(0, 84)
	_play_btn.pressed.connect(func() -> void: _handle("play"))
	_sheet_box.add_child(_play_btn)
	var classic_row := HBoxContainer.new()
	classic_row.add_theme_constant_override("separation", 10)
	_sheet_box.add_child(classic_row)
	_classic_btn = _row_button("Classic", "classic")
	classic_row.add_child(_classic_btn)
	_bonus_btn = _row_button("BonusRoute", "bonus")
	classic_row.add_child(_bonus_btn)
	_bonus_note = Typo.label("", Typo.ui_regular(), 17, Pal.with_alpha(Pal.CREAM, 0.6))
	_sheet_box.add_child(_bonus_note)
	_sheet_box.minimum_size_changed.connect(_layout)


func _icon_button(node_name: String, icon: String, cb: Callable) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.ICON
	b.icon_name = icon
	b.custom_minimum_size = Vector2(68, 68)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _row_button(node_name: String, action_name: String) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.GHOST
	b.font_size = 21
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _handle(action_name))
	return b


func _layout() -> void:
	if _scroll == null or size.x < 10.0:
		return
	var w := size.x
	var margin := clampf(w * 0.05, 22.0, 64.0)
	var content_w := minf(w - margin * 2.0, 640.0)
	var left := (w - content_w) * 0.5
	var top := safe_top - 6.0
	_back_btn.position = Vector2(left - 6.0, top)
	_back_btn.size = Vector2(68, 68)
	_journal_btn.position = Vector2(left + content_w - 62.0, top)
	_journal_btn.size = Vector2(68, 68)
	_heading.position = Vector2(left + 74.0, top - 2.0)
	_heading.size = Vector2(content_w - 300.0, 46)
	_subheading.position = Vector2(left + 76.0, top + 42.0)
	_subheading.size = Vector2(content_w - 160.0, 24)
	var total_w := _total.get_minimum_size().x
	_total.position = Vector2(left + content_w - 76.0 - total_w, top + 8.0)
	_total.size = Vector2(total_w, 50)
	_total_star.position = Vector2(_total.position.x - 32.0, top + 21.0)
	_total_star.size = Vector2(24, 24)
	var tabs_y := top + 82.0
	var tab_w := content_w / float(_city_tabs.size())
	for i in _city_tabs.size():
		_city_tabs[i].position = Vector2(left + tab_w * float(i), tabs_y)
		_city_tabs[i].size = Vector2(tab_w, 56)
	# Bottom sheet sized to its content.
	var pad := 28.0
	_sheet_box.position = Vector2(left, pad + 8.0)
	_sheet_box.size = Vector2(content_w, 0)
	var sheet_h := _sheet_box.get_combined_minimum_size().y + pad + 8.0 + maxf(safe_bottom, 18.0)
	_sheet.position = Vector2(0, size.y - sheet_h + (1.0 - _sheet_pop) * 30.0)
	_sheet.size = Vector2(w, sheet_h + 40.0)
	_sheet_box.size = Vector2(content_w, _sheet_box.get_combined_minimum_size().y)
	var map_top := tabs_y + 62.0
	_scroll.position = Vector2(0, map_top)
	_scroll.size = Vector2(w, maxf(120.0, size.y - sheet_h - map_top + 26.0))
	_map.custom_minimum_size = Vector2(w, maxf(_map.content_height(), _scroll.size.y))
	_coming.size = Vector2(w, 30)
	var last := _map.node_position(maxi(_map.nodes.size() - 1, 0))
	_coming.position = Vector2(0, last.y - JourneyMap.SPACING * 0.95)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# A faint grid of map meridians, like a printed city plan.
	var grid := Pal.with_alpha(Pal.LAVENDER, 0.05)
	var step := 90.0
	var x := fposmod(size.x * 0.5, step)
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)
		y += step


func _draw_sheet() -> void:
	var r := Rect2(Vector2.ZERO, _sheet.size)
	UiDraw.soft_shadow(_sheet, Rect2(0, 6, r.size.x, 60), 34, Pal.with_alpha(Pal.DEEP_NAVY, 0.7), 22.0, 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = SHEET
	sb.corner_radius_top_left = 34
	sb.corner_radius_top_right = 34
	sb.corner_detail = 12
	sb.border_color = Pal.with_alpha(Pal.CREAM, 0.14)
	sb.border_width_top = 2
	sb.anti_aliasing = true
	_sheet.draw_style_box(sb, r)
	# Grab handle.
	var c := Vector2(r.size.x * 0.5, 14.0)
	UiDraw.round_rect(_sheet, Rect2(c.x - 26.0, c.y - 3.0, 52.0, 6.0), 3, Pal.with_alpha(Pal.CREAM, 0.22))


func _animate(delta: float) -> void:
	if _scroll_goal_frames > 0:
		_scroll_goal_frames -= 1
		_apply_scroll_goal()
	if _sheet_pop < 1.0:
		_sheet_pop = minf(1.0, _sheet_pop + delta * 6.0)
		_sheet.modulate.a = 0.4 + 0.6 * _sheet_pop
		_layout()


## Opens the chapter on the player's current level ("you are here").
func show_screen() -> void:
	get_viewport().gui_release_focus()
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	# A finished chapter passes the baton to the next open city.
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


## Centres the selected stop in the visible part of the map. The scroll
## container only accepts the offset once it has taken the map's height, so
## the goal is re-applied for a few frames after opening.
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
	city = id
	selected_number = 1
	refresh_texts()
	_scroll_to_selected()


func _on_level_selected(number: int) -> void:
	if number != selected_number:
		_sheet_pop = 0.0
	selected_number = number
	refresh_texts()
	# Keep the chosen stop clear of the sheet and the header.
	var p := _map.node_position(clampi(number - 1, 0, maxi(_map.nodes.size() - 1, 0)))
	var view_top := float(_scroll.scroll_vertical)
	if p.y - 80.0 < view_top or p.y + 110.0 > view_top + _scroll.size.y:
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
	for i in JourneyCatalog.CITY_ORDER.size():
		var id: String = JourneyCatalog.CITY_ORDER[i]
		var tab := _city_tabs[i]
		var playable := JourneyCatalog.has_chapter(id)
		tab.text = Loc.t("journey.chapter." + id)
		tab.tooltip_text = "" if playable else "%s · %s" % [Loc.t("journey.chapter." + id), Loc.t("journey.city_soon")]
		tab.disabled = not playable
		tab.kind = SoftButton.Kind.ON if id == city else SoftButton.Kind.GHOST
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
	_map.set_nodes(nodes, selected_number, remaining)
	_coming.text = Loc.t("journey.coming", [remaining]) if remaining > 0 else ""
	_coming.visible = remaining > 0

	var level := selected_level()
	if level != null:
		var level_id := String(level.id)
		var unlocked := JourneyBook.is_unlocked(journey, level, all_pass)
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
		_play_btn.text = Loc.t("journey.play_level", [level.number])
		_play_btn.disabled = not unlocked
		_play_btn.kind = SoftButton.Kind.PRIMARY if unlocked else SoftButton.Kind.SECONDARY
		_play_btn.tooltip_text = level.title()

	_classic_btn.text = Loc.t("journey.classic_route")
	_classic_btn.tooltip_text = Loc.t("a11y.play")
	var bonus_open := Save.bonus_unlocked()
	_bonus_btn.disabled = not bonus_open
	_bonus_btn.text = Loc.t("menu.bonus")
	_bonus_btn.tooltip_text = Loc.t("menu.bonus" if bonus_open else "menu.bonus_requirement")
	_bonus_note.text = Loc.t("menu.bonus_record", [Save.best_score("bonus")]) if bonus_open else Loc.t("menu.bonus_requirement")
	_layout()
