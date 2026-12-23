class_name V2ChapterScreen
extends FullScreenPage
## Handcrafted Sarajevo 2.0 Experimental Chapter hub.
## Features:
##   - Clean safe-area header with Back, chapter title, and star progress (0 / 15)
##   - Local Cat Naming card (cycle curated Bosnian/cozy names or type a custom name)
##   - Sarajevo 2.0 Keepsake Shelf (5 earned mementos)
##   - 5 distinct level cards showing each stage's unique mechanic, stars, best
##     Roof Flow, and direct Play button (keeping legacy 60 levels untouched).

signal play_v2_level(level_id: String)

var _back_btn: SoftButton
var _heading: Label
var _subheading: Label
var _star_icon: JourneyWidgets.StarIcon
var _star_label: Label
var _scroll: ScrollContainer
var _content: VBoxContainer

var _cat_name_title: Label
var _cat_name_input: LineEdit
var _cat_preset_btn: SoftButton
var _keepsake_title: Label
var _keepsake_row: HBoxContainer
var _keepsake_badges: Dictionary = {}
var _level_cards: Array[Dictionary] = []
var _footer_note: Label


func _build() -> void:
	_back_btn = SoftButton.new()
	_back_btn.name = "V2Back"
	_back_btn.kind = SoftButton.Kind.ICON
	_back_btn.icon_name = "back"
	_back_btn.custom_minimum_size = Vector2(64, 64)
	_back_btn.pressed.connect(close)
	add_child(_back_btn)

	_heading = Typo.label("", Typo.heading(), 34, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_heading)
	_subheading = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 2.0), 14, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_subheading)

	_star_icon = JourneyWidgets.StarIcon.new(22.0)
	_star_icon.earned = true
	add_child(_star_icon)
	_star_label = Typo.label("", Typo.ui_semibold(), 22, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_star_label)

	_scroll = ScrollContainer.new()
	_scroll.name = "V2Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	_scroll.add_child(_content)

	# --- Companion (Local Cat Name + Keepsake Shelf) card ------------------
	var companion := _make_card_box()

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	companion.add_child(name_row)

	_cat_name_title = Typo.label("", Typo.ui_semibold(), 17, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
	_cat_name_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_cat_name_title)

	_cat_name_input = LineEdit.new()
	_cat_name_input.name = "CatNameInput"
	_cat_name_input.max_length = V2Book.MAX_NAME_LEN
	_cat_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_name_input.custom_minimum_size = Vector2(120, 44)
	_cat_name_input.add_theme_font_override("font", Typo.ui_semibold())
	_cat_name_input.add_theme_font_size_override("font_size", 20)
	_cat_name_input.add_theme_color_override("font_color", UiTokens.INK_IVORY)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.20, 0.90)
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.45)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	_cat_name_input.add_theme_stylebox_override("normal", sb)
	_cat_name_input.add_theme_stylebox_override("focus", sb)
	_cat_name_input.text_submitted.connect(_on_name_committed)
	_cat_name_input.focus_exited.connect(func() -> void: _on_name_committed(_cat_name_input.text))
	name_row.add_child(_cat_name_input)

	_cat_preset_btn = SoftButton.new()
	_cat_preset_btn.name = "CycleCatName"
	_cat_preset_btn.kind = SoftButton.Kind.SUBTLE
	_cat_preset_btn.font_size = 16
	_cat_preset_btn.corner_radius_override = 12
	_cat_preset_btn.custom_minimum_size = Vector2(96, 44)
	_cat_preset_btn.pressed.connect(_cycle_cat_name)
	name_row.add_child(_cat_preset_btn)

	_keepsake_title = Typo.label("", Typo.ui_medium(), 15, Pal.with_alpha(UiTokens.INK_SECONDARY, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
	companion.add_child(_keepsake_title)

	_keepsake_row = HBoxContainer.new()
	_keepsake_row.add_theme_constant_override("separation", 8)
	companion.add_child(_keepsake_row)
	for ks_id: String in V2Catalog.KEEPSAKES.keys():
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(0, 46)
		var lbl := Typo.label("", Typo.ui_semibold(), 13, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_CENTER)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chip.add_child(lbl)
		_keepsake_row.add_child(chip)
		_keepsake_badges[ks_id] = {"panel": chip, "label": lbl}

	# --- 5 Sarajevo 2.0 Level Cards ----------------------------------------
	for lv in V2Catalog.all_levels():
		var card_box := _make_card_box()

		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 10)
		card_box.add_child(header)

		var left_stack := VBoxContainer.new()
		left_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_stack.add_theme_constant_override("separation", 2)
		header.add_child(left_stack)

		var mech_lbl := Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 1.6), 13, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_LEFT)
		left_stack.add_child(mech_lbl)

		var title_lbl := Typo.label("", Typo.heading_soft(), 26, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_stack.add_child(title_lbl)

		var stars_row := HBoxContainer.new()
		stars_row.add_theme_constant_override("separation", 4)
		stars_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(stars_row)
		var star_nodes: Array[JourneyWidgets.StarIcon] = []
		for _s in 3:
			var si := JourneyWidgets.StarIcon.new(20.0)
			stars_row.add_child(si)
			star_nodes.append(si)

		var story_lbl := Typo.label("", Typo.ui_regular(), 17, Pal.with_alpha(UiTokens.INK_IVORY, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
		story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_box.add_child(story_lbl)

		var obj_rows: Array[JourneyWidgets.ObjectiveRow] = []
		for _o in 3:
			var r := JourneyWidgets.ObjectiveRow.new()
			card_box.add_child(r)
			obj_rows.append(r)

		var bottom_row := HBoxContainer.new()
		bottom_row.add_theme_constant_override("separation", 10)
		card_box.add_child(bottom_row)

		var meta_lbl := Typo.label("", Typo.ui_medium(), 15, Pal.with_alpha(UiTokens.INK_SECONDARY, 0.88), HORIZONTAL_ALIGNMENT_LEFT)
		meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom_row.add_child(meta_lbl)

		var play_btn := SoftButton.new()
		play_btn.name = "Play_" + lv.id
		play_btn.font_size = 19
		play_btn.corner_radius_override = 16
		play_btn.custom_minimum_size = Vector2(182, 52)
		play_btn.sound = "ui_confirm"
		var captured_id := lv.id
		play_btn.pressed.connect(func() -> void: _on_play_level(captured_id))
		bottom_row.add_child(play_btn)

		_level_cards.append({
			"level": lv,
			"mech": mech_lbl,
			"title": title_lbl,
			"story": story_lbl,
			"stars": star_nodes,
			"objectives": obj_rows,
			"meta": meta_lbl,
			"play": play_btn,
		})

	_footer_note = Typo.label("", Typo.ui_regular(), 15, Pal.with_alpha(UiTokens.INK_MUTED, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
	_footer_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_footer_note)


func _make_card_box() -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.16, 0.26, 0.96)
	sb.corner_radius_top_left = 20
	sb.corner_radius_top_right = 20
	sb.corner_radius_bottom_left = 20
	sb.corner_radius_bottom_right = 20
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.24)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	_content.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


func show_chapter() -> void:
	get_viewport().gui_release_focus()
	open()


func _on_name_committed(raw_text: String) -> void:
	var clean := V2Book.sanitize_cat_name(raw_text)
	if _cat_name_input.text != clean:
		_cat_name_input.text = clean
	if clean != Collection.v2_cat_name():
		Collection.set_v2_cat_name(clean)


func _cycle_cat_name() -> void:
	var cur := Collection.v2_cat_name()
	var idx := V2Book.PRESET_NAMES.find(cur)
	var next_name: String = V2Book.PRESET_NAMES[(idx + 1) % V2Book.PRESET_NAMES.size()]
	Collection.set_v2_cat_name(next_name)
	_cat_name_input.text = next_name


func _on_play_level(level_id: String) -> void:
	var lv := V2Catalog.level(level_id)
	if lv != null and V2Book.is_unlocked(Collection.v2(), lv):
		play_v2_level.emit(level_id)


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

	var star_w := _star_label.get_minimum_size().x
	_star_label.position = Vector2(left + content_w - star_w, top + 12.0)
	_star_label.size = Vector2(star_w, 40)
	_star_icon.position = Vector2(_star_label.position.x - 28.0, top + 21.0)
	_star_icon.size = Vector2(22, 22)

	var head_x := _back_btn.position.x + 72.0
	var head_w := maxf(120.0, _star_icon.position.x - head_x - 8.0)
	_heading.position = Vector2(head_x, top - 2.0)
	_heading.size = Vector2(head_w, 40)
	_subheading.position = Vector2(head_x + 2.0, top + 38.0)
	_subheading.size = Vector2(maxf(head_w, content_w - 140.0), 22)

	var list_top := top + 74.0
	_scroll.position = Vector2(left, list_top)
	_scroll.size = Vector2(content_w, maxf(180.0, size.y - list_top - maxf(safe_bottom, 16.0)))
	_content.custom_minimum_size = Vector2(content_w, 0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("101829"))
	if _scroll != null:
		draw_line(Vector2(0, _scroll.position.y - 4.0), Vector2(size.x, _scroll.position.y - 4.0), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.24), 1.5)


func refresh_texts() -> void:
	if _heading == null:
		return
	var v2 := Collection.v2()
	_heading.text = Loc.t("v2.chapter.title")
	_subheading.text = Loc.t("v2.chapter.subtitle").to_upper()
	_star_label.text = "%d / %d" % [V2Book.total_stars(v2), V2Book.total_max_stars()]
	_back_btn.tooltip_text = Loc.t("journey.back")

	_cat_name_title.text = Loc.t("v2.cat_name.label")
	if not _cat_name_input.has_focus():
		_cat_name_input.text = V2Book.cat_name(v2)
	_cat_preset_btn.text = Loc.t("v2.cat_name.shuffle")
	_keepsake_title.text = Loc.t("v2.keepsakes.title", [(v2.get("keepsakes", []) as Array).size(), V2Catalog.KEEPSAKES.size()])

	for ks_id: String in _keepsake_badges.keys():
		var info: Dictionary = _keepsake_badges[ks_id]
		var earned := V2Book.has_keepsake(v2, ks_id)
		var panel: PanelContainer = info.panel
		var lbl: Label = info.label
		var col: Color = V2Catalog.KEEPSAKES[ks_id].color
		var sb := StyleBoxFlat.new()
		sb.bg_color = Pal.with_alpha(col, 0.22) if earned else Color(0.07, 0.10, 0.17, 0.72)
		sb.corner_radius_top_left = 12
		sb.corner_radius_top_right = 12
		sb.corner_radius_bottom_left = 12
		sb.corner_radius_bottom_right = 12
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Pal.with_alpha(col, 0.75) if earned else Pal.with_alpha(UiTokens.INK_MUTED, 0.25)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		panel.add_theme_stylebox_override("panel", sb)
		lbl.text = ("★ " if earned else "· ") + Loc.t("v2.keepsake." + ks_id)
		lbl.add_theme_color_override("font_color", UiTokens.INK_IVORY if earned else Pal.with_alpha(UiTokens.INK_MUTED, 0.65))

	for row in _level_cards:
		var lv: V2Level = row.level
		var entry := V2Book.entry(v2, lv.id)
		var unlocked := V2Book.is_unlocked(v2, lv)
		var cleared := V2Book.is_cleared(v2, lv.id)
		var mask := int(entry.stars)
		(row.mech as Label).text = "%s · %s" % [Loc.t("journey.level_caption", [lv.number]).to_upper(), lv.mechanic_label().to_upper()]
		(row.title as Label).text = lv.title()
		(row.story as Label).text = lv.story()
		var s_nodes: Array = row.stars
		for i in s_nodes.size():
			(s_nodes[i] as JourneyWidgets.StarIcon).earned = (mask & (1 << i)) != 0
		var o_rows: Array = row.objectives
		for i in o_rows.size():
			var obj: V2Objective = lv.objectives[i] if i < lv.objectives.size() else null
			(o_rows[i] as JourneyWidgets.ObjectiveRow).visible = obj != null
			if obj != null:
				(o_rows[i] as JourneyWidgets.ObjectiveRow).set_objective(obj.describe(), (mask & (1 << i)) != 0)
		var best_score := int(entry.best)
		var best_flow := int(entry.best_flow)
		if cleared:
			(row.meta as Label).text = Loc.t("v2.card.stats", [best_score, best_flow])
		elif unlocked:
			(row.meta as Label).text = Loc.t("v2.card.jumps", [lv.jump_count()])
		else:
			(row.meta as Label).text = Loc.t("journey.locked", [maxi(lv.number - 1, 1)])
		var btn: SoftButton = row.play
		btn.disabled = not unlocked
		btn.kind = SoftButton.Kind.PRIMARY if (unlocked and not cleared) else (SoftButton.Kind.SECONDARY if cleared else SoftButton.Kind.SUBTLE)
		btn.lead_icon = ("refresh" if cleared else "play") if unlocked else "lock"
		btn.text = Loc.t("journey.replay") if cleared else (Loc.t("v2.card.play") if unlocked else Loc.t("collection.locked"))
		btn.queue_redraw()

	_footer_note.text = Loc.t("v2.chapter.isolated_note")
	_layout()
