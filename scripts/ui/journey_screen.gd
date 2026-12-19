class_name JourneyScreen
extends ModalOverlay
## Journey chapter screen: city tabs, the level path for the chapter, the
## selected level's story and star objectives, and Play. Classic and Bonus,
## the original handcrafted routes, are reachable from here with their own
## records, and the travel journal opens from the footer.

signal play_level(level_id: String)
signal classic_pressed
signal bonus_pressed
signal journal_pressed

var city := "sarajevo"
var selected_number := 1

var _heading: Label
var _total: Label
var _city_tabs: Array[SoftButton] = []
var _path: JourneyWidgets.ChapterPath
var _caption: Label
var _title: Label
var _story: Label
var _rows: Array[JourneyWidgets.ObjectiveRow] = []
var _best: Label
var _locked_note: Label
var _play_btn: SoftButton
var _coming: Label
var _classic_caption: Label
var _classic_btn: SoftButton
var _bonus_btn: SoftButton
var _bonus_note: Label
var _journal_btn: SoftButton
var _back_btn: SoftButton


func _init() -> void:
	_max_width = 620.0
	_pad_x = 30.0
	_pad_top = 40.0
	_pad_bottom = 26.0


func _build_content() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	content.add_child(head)
	_heading = Typo.label("", Typo.heading(), 42, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_heading)
	var star := JourneyWidgets.StarIcon.new(26.0)
	star.earned = true
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(star)
	_total = Typo.label("", Typo.ui_semibold(), 24, Pal.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_total)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	content.add_child(tabs)
	for id: String in JourneyCatalog.CITY_ORDER:
		var tab := SoftButton.new()
		tab.name = "City_" + id
		tab.font_size = 21
		tab.custom_minimum_size = Vector2(0, 50)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void: _select_city(id))
		tabs.add_child(tab)
		_city_tabs.append(tab)

	_path = JourneyWidgets.ChapterPath.new()
	_path.name = "ChapterPath"
	_path.custom_minimum_size = Vector2(0, 210)
	_path.level_selected.connect(_on_level_selected)
	content.add_child(_path)
	_coming = add_caption("", 18, Pal.with_alpha(Pal.CREAM, 0.6))

	var box := add_inset(Color(0.05, 0.07, 0.13, 0.42))
	_caption = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 2.5), 18, Pal.with_alpha(Pal.AMBER, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(_caption)
	_title = Typo.label("", Typo.heading_soft(), 36, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_story = Typo.label("", Typo.ui_regular(), 20, Pal.with_alpha(Pal.CREAM, 0.78), HORIZONTAL_ALIGNMENT_LEFT)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_story)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	for i in 3:
		var row := JourneyWidgets.ObjectiveRow.new()
		box.add_child(row)
		_rows.append(row)
	_best = Typo.label("", Typo.ui_medium(), 19, Pal.with_alpha(Pal.CREAM, 0.6), HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(_best)
	_locked_note = Typo.label("", Typo.ui_medium(), 20, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_locked_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_locked_note)
	# Wrapped labels inside the inset follow the card width.
	for l: Label in [_title, _story, _locked_note]:
		_wrap_labels.append(l)
	for row in _rows:
		_wrap_labels.append(row.label)

	add_spacer(2)
	_play_btn = add_button("", SoftButton.Kind.PRIMARY, "play", 78.0, 30, "ui_confirm")

	add_spacer(4)
	_classic_caption = add_caption("", 17, Pal.with_alpha(Pal.CREAM, 0.55))
	var classic_row := HBoxContainer.new()
	classic_row.add_theme_constant_override("separation", 10)
	content.add_child(classic_row)
	_classic_btn = _row_button("Classic", "classic")
	classic_row.add_child(_classic_btn)
	_bonus_btn = _row_button("BonusRoute", "bonus")
	classic_row.add_child(_bonus_btn)
	_bonus_note = add_caption("", 17, Pal.with_alpha(Pal.CREAM, 0.6))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	content.add_child(footer)
	_journal_btn = _row_button("Journal", "journal")
	footer.add_child(_journal_btn)
	_back_btn = _row_button("Back", "close")
	_back_btn.kind = SoftButton.Kind.GHOST
	footer.add_child(_back_btn)
	action.connect(_handle)


func _row_button(node_name: String, action_name: String) -> SoftButton:
	var b := SoftButton.new()
	b.name = node_name
	b.kind = SoftButton.Kind.SECONDARY
	b.font_size = 23
	b.custom_minimum_size = Vector2(0, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _on_action(action_name))
	return b


func _layout_card() -> void:
	if is_instance_valid(_path):
		# Short screens (landscape web, small phones) get a flatter path.
		_path.custom_minimum_size.y = 150.0 if size.y < 1060.0 else 210.0
		_pad_top = 28.0 if size.y < 1060.0 else 40.0
	super._layout_card()


## Opens the chapter on the player's current level ("you are here").
func show_screen() -> void:
	get_viewport().gui_release_focus()
	var ch := JourneyCatalog.chapter(city)
	var current := JourneyBook.current_level(Collection.journey(), ch)
	selected_number = current.number if current != null else 1
	open()


func selected_level() -> JourneyLevel:
	var ch := JourneyCatalog.chapter(city)
	return ch.level_at(selected_number) if ch != null else null


func _select_city(id: String) -> void:
	if not JourneyCatalog.has_chapter(id):
		return
	city = id
	refresh_texts()


func _on_level_selected(number: int) -> void:
	selected_number = number
	refresh_texts()


func _handle(id: String) -> void:
	match id:
		"play":
			var level := selected_level()
			if level != null and JourneyBook.is_unlocked(Collection.journey(), level):
				play_level.emit(String(level.id))
		"classic":
			classic_pressed.emit()
		"bonus":
			if Save.bonus_unlocked():
				bonus_pressed.emit()
		"journal":
			journal_pressed.emit()
		"close":
			close()


func refresh_texts() -> void:
	if _heading == null:
		return
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	_heading.text = Loc.t("journey.heading")
	_total.text = "%d / %d" % [JourneyBook.chapter_stars(journey, ch), ch.max_stars() if ch != null else 0]
	for i in JourneyCatalog.CITY_ORDER.size():
		var id: String = JourneyCatalog.CITY_ORDER[i]
		var tab := _city_tabs[i]
		var playable := JourneyCatalog.has_chapter(id)
		# Cities still ahead show their name on a quiet, disabled tab; the
		# tooltip carries the "later" note (labels stay short in every language).
		tab.text = Loc.t("journey.chapter." + id)
		tab.tooltip_text = "" if playable else "%s · %s" % [Loc.t("journey.chapter." + id), Loc.t("journey.city_soon")]
		tab.disabled = not playable
		tab.kind = SoftButton.Kind.PRIMARY if id == city else (SoftButton.Kind.SECONDARY if playable else SoftButton.Kind.GHOST)
		tab.queue_redraw()
	var current := JourneyBook.current_level(journey, ch)
	var nodes: Array[Dictionary] = []
	if ch != null:
		for level in ch.levels:
			var level_id := String(level.id)
			nodes.append({
				"number": level.number,
				"unlocked": JourneyBook.is_unlocked(journey, level),
				"cleared": JourneyBook.is_cleared(journey, level_id),
				"stars": JourneyBook.stars(journey, level_id),
				"current": level == current and not JourneyBook.is_cleared(journey, level_id),
				"milestone": level.milestone,
			})
	var remaining := JourneyChapter.SLOTS - (ch.level_count() if ch != null else 0)
	_path.set_nodes(nodes, selected_number, remaining)
	_coming.text = Loc.t("journey.coming", [remaining]) if remaining > 0 else ""
	_coming.visible = remaining > 0

	var level := selected_level()
	if level != null:
		var level_id := String(level.id)
		var unlocked := JourneyBook.is_unlocked(journey, level)
		var mask := JourneyBook.star_mask(journey, level_id)
		_caption.text = Loc.t("journey.milestone_caption" if level.milestone else "journey.level_caption", [level.number])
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
		_locked_note.text = Loc.t("journey.locked", [level.number - 1])
		_locked_note.visible = not unlocked
		_play_btn.text = Loc.t("journey.play_level", [level.number])
		_play_btn.disabled = not unlocked
		_play_btn.kind = SoftButton.Kind.PRIMARY if unlocked else SoftButton.Kind.SECONDARY
		_play_btn.tooltip_text = level.title()

	_classic_caption.text = Loc.t("journey.classic_routes")
	_classic_btn.text = Loc.t("menu.classic")
	_classic_btn.tooltip_text = Loc.t("a11y.play")
	var bonus_open := Save.bonus_unlocked()
	_bonus_btn.disabled = not bonus_open
	# Locked state reads from the disabled style and the note below.
	_bonus_btn.text = Loc.t("menu.bonus")
	_bonus_btn.tooltip_text = Loc.t("menu.bonus" if bonus_open else "menu.bonus_requirement")
	_bonus_note.text = Loc.t("menu.bonus_record", [Save.best_score("bonus")]) if bonus_open else Loc.t("menu.bonus_requirement")
	_journal_btn.text = Loc.t("journey.journal")
	_back_btn.text = Loc.t("journey.back")
	_queue_layout()
