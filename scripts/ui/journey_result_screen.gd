class_name JourneyResultScreen
extends ModalOverlay
## Shown when a Journey level is completed: the level name, three stars that
## pop in one after another (new ones sparkle), the objective list, score and
## best, an optional postcard announcement, and Next level / Play again /
## Levels. Falls use the shared Game Over card instead.

var level_id := ""
var _result: Dictionary = {}
var _score := 0
var _caption: Label
var _title: Label
var _subtitle: Label
var _stars: Array[JourneyWidgets.StarIcon] = []
var _rows: Array[JourneyWidgets.ObjectiveRow] = []
var _score_line: Label
var _record_chip: RecordChip
var _postcard_line: Label
var _postcard_btn: SoftButton
var _next_btn: SoftButton
var _again_btn: SoftButton
var _levels_btn: SoftButton
var _save_note: Label
var _t := 0.0
var _star_clock := 0.0


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 560.0
	_pad_top = 38.0


func _build_content() -> void:
	_caption = add_caption("", 18, Pal.with_alpha(Pal.AMBER, 0.92))
	_title = add_title("", 48, Pal.CREAM)
	_subtitle = add_subtitle("", 22)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 18)
	star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(star_row)
	for i in 3:
		var s := JourneyWidgets.StarIcon.new(62.0 if i == 1 else 52.0)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		star_row.add_child(s)
		_stars.append(s)
	var box := add_inset(Color(0.05, 0.07, 0.13, 0.4))
	for i in 3:
		var row := JourneyWidgets.ObjectiveRow.new()
		box.add_child(row)
		_rows.append(row)
		_wrap_labels.append(row.label)
	_score_line = Typo.label("", Typo.ui_medium(), 22, Pal.with_alpha(Pal.CREAM, 0.88))
	content.add_child(_score_line)
	_record_chip = RecordChip.new()
	content.add_child(_record_chip)
	_postcard_line = add_caption("", 21, Pal.AMBER)
	_postcard_btn = add_button("", SoftButton.Kind.PRIMARY, "postcard", 76.0, 28, "ui_confirm")
	_next_btn = add_button("", SoftButton.Kind.PRIMARY, "next", 80.0, 30, "ui_confirm")
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	content.add_child(row2)
	_again_btn = SoftButton.new()
	_again_btn.name = "PlayAgain"
	_again_btn.kind = SoftButton.Kind.SECONDARY
	_again_btn.font_size = 24
	_again_btn.custom_minimum_size = Vector2(0, 62)
	_again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_again_btn.pressed.connect(func() -> void: _on_action("replay"))
	row2.add_child(_again_btn)
	_levels_btn = SoftButton.new()
	_levels_btn.name = "Levels"
	_levels_btn.kind = SoftButton.Kind.SECONDARY
	_levels_btn.font_size = 24
	_levels_btn.custom_minimum_size = Vector2(0, 62)
	_levels_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_levels_btn.pressed.connect(func() -> void: _on_action("levels"))
	row2.add_child(_levels_btn)
	_save_note = add_caption("", 17, Pal.with_alpha(Pal.CREAM, 0.6))


## [param summary] is Game's run summary with "journey" = JourneyBook.record().
func show_result(summary: Dictionary) -> void:
	_result = summary.get("journey", {})
	level_id = str(summary.get("level_id", _result.get("level_id", "")))
	_score = int(summary.get("score", 0))
	_star_clock = 0.0
	for s in _stars:
		s.pop = 0.0
		s.glow = 0.0
	open()


## Which button the postcard flow should lead with (for tests and focus).
func has_postcard() -> bool:
	return str(_result.get("postcard", "")) != ""


func refresh_texts() -> void:
	if _title == null:
		return
	var level := JourneyCatalog.level(level_id)
	if level == null:
		return
	var mask := int(_result.get("star_mask", 0))
	var met: Array = _result.get("met", [])
	_caption.text = Loc.t("journey.level_caption", [level.number])
	_title.text = level.title()
	var chapter_done := level.milestone and bool(_result.get("first_clear", false))
	_subtitle.text = Loc.t("journey.chapter_complete" if chapter_done else "journey.complete_title")
	for i in 3:
		_stars[i].earned = (mask & (1 << i)) != 0
	for i in _rows.size():
		var objective: JourneyObjective = level.objectives[i] if i < level.objectives.size() else null
		_rows[i].visible = objective != null
		if objective != null:
			_rows[i].set_objective(objective.describe(), i < met.size() and bool(met[i]))
	_score_line.text = "%s %d   ·   %s" % [Loc.t("complete.score"), _score, Loc.t("journey.best", [int(_result.get("best", _score))])]
	_record_chip.set_text(Loc.t("journey.new_record"))
	_record_chip.visible = bool(_result.get("new_record", false))
	var postcard := has_postcard()
	_postcard_line.text = Loc.t("journey.postcard_arrived")
	_postcard_line.visible = postcard
	_postcard_btn.text = Loc.t("journey.read_postcard")
	_postcard_btn.visible = postcard
	var next_id := str(_result.get("next_level", ""))
	_next_btn.text = Loc.t("journey.next")
	_next_btn.visible = next_id != "" and bool(_result.get("next_unlocked", false)) and not postcard
	_again_btn.text = Loc.t("journey.replay")
	_levels_btn.text = Loc.t("journey.levels")
	_save_note.text = Loc.t("journey.save_error")
	_save_note.visible = not bool(_result.get("saved", true))
	_queue_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if not is_open():
		return
	_t += delta
	_star_clock += delta
	# Stars pop in one after another; newly earned ones get a short glow.
	var fresh: Array = _result.get("new_stars", [])
	for i in 3:
		var local := _star_clock - 0.35 - float(i) * 0.28
		var k := clampf(local / 0.32, 0.0, 1.0)
		var overshoot := 1.0 + 0.22 * sin(k * PI)
		_stars[i].pop = k * overshoot if k < 1.0 else 1.0
		if fresh.has(i):
			_stars[i].glow = clampf(1.0 - absf(local - 0.3) / 0.9, 0.0, 1.0)
		if local > 0.0 and local - delta <= 0.0 and _stars[i].earned:
			Audio.play_sfx("perfect" if fresh.has(i) else "ui_click", 0.02, -6.0 if fresh.has(i) else -9.0)
	queue_redraw()


func _draw() -> void:
	super._draw()
	if not is_open() or card == null:
		return
	var r := card.get_global_rect()
	var cx := r.position.x + r.size.x * 0.5
	for i in 9:
		var ang := float(i) * 0.7 + 0.4
		var rx := r.size.x * 0.5 + 18.0 + 14.0 * sin(float(i) * 1.3)
		var px := cx + cos(ang) * rx * 1.02
		var py := r.position.y + r.size.y * (0.08 + 0.84 * fposmod(float(i) * 0.37 + 0.11, 1.0)) + sin(_t * 1.7 + float(i)) * 9.0
		if px < 14.0 or px > size.x - 14.0:
			continue
		var tw := 0.45 + 0.55 * absf(sin(_t * 2.1 + float(i) * 1.4))
		UiDraw.sparkle(self, Vector2(px, py), (7.0 + 5.0 * (i % 3)) * tw * clampf(_appear, 0.0, 1.0), Pal.with_alpha(Pal.AMBER if i % 2 == 0 else Pal.CREAM, 0.75 * tw * _appear))
