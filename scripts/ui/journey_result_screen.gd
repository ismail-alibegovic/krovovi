class_name JourneyResultScreen
extends ModalOverlay
## The end of a Journey level. On completion: the level name, three stars
## that pop in one after another with a rising chime (and an optional light
## haptic), the objective rows filling in step with them, score and best, the
## postcard announcement on the chapter finale, and Next level / Play again /
## Levels. On a fall the same card stays in the Journey: how far the cat got,
## the stars still within reach, and Try again / Levels.

var level_id := ""
var _result: Dictionary = {}
var _score := 0
var _caption: Label
var _title: Label
var _subtitle: Label
var _stars: Array[JourneyWidgets.StarIcon] = []
var _rows: Array[JourneyWidgets.ObjectiveRow] = []
var _score_line: Label
var _coin_line: Label
var _record_chip: RecordChip
var _postcard_line: Label
var _postcard_btn: SoftButton
var _next_btn: SoftButton
var _retry_btn: SoftButton
var _revive_btn: SoftButton
var _revive_coins_btn: SoftButton
var _double_btn: SoftButton
var _ad_status: Label
## "complete" or "fall".
var mode := "complete"
var _progress_line: Label
var _again_btn: SoftButton
var _levels_btn: SoftButton
var _save_note: Label
var _t := 0.0
var _star_clock := 0.0
var _sounded := -1
var _jumps := 0
var _total := 0
var _coins := 0
var _double_amount := 0
var _can_revive_ad := false
var _can_revive_coins := false
var _reason := ""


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
	_progress_line = Typo.label("", Typo.ui_medium(), 21, Pal.with_alpha(Pal.CREAM, 0.8))
	content.add_child(_progress_line)
	_score_line = Typo.label("", Typo.ui_medium(), 22, Pal.with_alpha(Pal.CREAM, 0.88))
	content.add_child(_score_line)
	_coin_line = add_caption("", 19, Pal.AMBER)
	_coin_line.hide()
	_record_chip = RecordChip.new()
	content.add_child(_record_chip)
	_postcard_line = add_caption("", 21, Pal.AMBER)
	_postcard_btn = add_button("", SoftButton.Kind.PRIMARY, "postcard", 76.0, 28, "ui_confirm")
	_next_btn = add_button("", SoftButton.Kind.PRIMARY, "next", 80.0, 30, "ui_confirm")
	_retry_btn = add_button("", SoftButton.Kind.PRIMARY, "replay", 80.0, 30, "ui_confirm")
	_revive_btn = add_button("", SoftButton.Kind.SECONDARY, "revive", 60.0, 23)
	_revive_btn.hide()
	_revive_coins_btn = add_button("", SoftButton.Kind.SECONDARY, "revive_coins", 58.0, 22)
	_revive_coins_btn.hide()
	_double_btn = add_button("", SoftButton.Kind.SECONDARY, "double_coins", 60.0, 23)
	_double_btn.hide()
	_ad_status = add_caption("", 17, Pal.AMBER)
	_ad_status.hide()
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
	_coins = int(summary.get("coins_earned", 0))
	_double_amount = 0
	_can_revive_ad = false
	_can_revive_coins = false
	_ad_status.hide()
	mode = "complete"
	_jumps = int(summary.get("jumps", 0))
	_total = int(summary.get("total_jumps", 0))
	_reason = str(summary.get("failure_reason", ""))
	_star_clock = 0.0
	_sounded = -1
	for s in _stars:
		s.pop = 0.0
		s.glow = 0.0
	for row in _rows:
		row.star.pop = 0.0
	open()


## A fall inside a Journey level: the card keeps the level's context.
func show_fall(summary: Dictionary) -> void:
	show_result(summary)
	mode = "fall"
	_star_clock = 10.0
	refresh_texts()


func show_revive_options(ad_available: bool, coins_available: bool) -> void:
	_can_revive_ad = ad_available
	_can_revive_coins = coins_available
	refresh_texts()


func show_double_offer(amount: int) -> void:
	_double_amount = amount
	refresh_texts()


func offer_status(key: String, locked: bool) -> void:
	_ad_status.visible = true
	_ad_status.text = Loc.t(key)
	_revive_btn.disabled = locked
	_revive_coins_btn.disabled = locked
	_double_btn.disabled = locked
	_queue_layout()


## Which button the postcard flow should lead with (for tests and focus).
func has_postcard() -> bool:
	return str(_result.get("postcard", "")) != ""


func refresh_texts() -> void:
	if _title == null:
		return
	var level := JourneyCatalog.level(level_id)
	if level == null:
		return
	var fall := mode == "fall"
	var mask := int(_result.get("star_mask", 0))
	var met: Array = _result.get("met", [])
	_caption.text = Loc.t("journey.level_caption", [level.number])
	_title.text = level.title()
	var chapter_done := JourneyCatalog.chapter_finale(level) == level and bool(_result.get("first_clear", false))
	if fall:
		var known := _reason in ["too_short", "too_far", "missed_edge"]
		_subtitle.text = Loc.t("failure.hint." + _reason) if known else Loc.t("journey.fall_title")
	elif chapter_done:
		_subtitle.text = Loc.t("journey.chapter_complete", [Loc.t("journey.chapter." + level.city)])
	else:
		_subtitle.text = Loc.t("journey.complete_title")
	for i in 3:
		# A fall shows the stars already kept from earlier runs.
		_stars[i].earned = (mask & (1 << i)) != 0
	for i in _rows.size():
		var objective: JourneyObjective = level.objectives[i] if i < level.objectives.size() else null
		_rows[i].visible = objective != null
		if objective != null:
			var done := (mask & (1 << i)) != 0 if fall else (i < met.size() and bool(met[i]))
			_rows[i].set_objective(objective.describe(), done)
			if fall:
				_rows[i].star.pop = 1.0
	_progress_line.text = Loc.t("journey.fall_progress", [_jumps, _total])
	_progress_line.visible = fall
	_score_line.text = "%s %d   ·   %s" % [Loc.t("complete.score"), _score, Loc.t("journey.best", [int(_result.get("best", _score))])]
	_coin_line.visible = not fall and _coins > 0
	_coin_line.text = Loc.t("collection.result", [_coins])
	_record_chip.set_text(Loc.t("journey.new_record"))
	_record_chip.visible = bool(_result.get("new_record", false)) and not fall
	var postcard := has_postcard() and not fall
	_postcard_line.text = Loc.t("journey.postcard_arrived")
	_postcard_line.visible = postcard
	_postcard_btn.text = Loc.t("journey.read_postcard")
	_postcard_btn.visible = postcard
	var next_id := str(_result.get("next_level", ""))
	_next_btn.text = Loc.t("journey.next")
	_next_btn.visible = not fall and next_id != "" and bool(_result.get("next_unlocked", false)) and not postcard
	_retry_btn.text = Loc.t("journey.try_again")
	_retry_btn.visible = fall
	_revive_btn.visible = fall and _can_revive_ad
	_revive_btn.disabled = false
	_revive_btn.text = Loc.t("ads.continue_video")
	_revive_coins_btn.visible = fall and _can_revive_coins
	_revive_coins_btn.disabled = false
	_revive_coins_btn.text = Loc.t("journey.continue_coins", [KrovoviStoreCatalog.JOURNEY_CONTINUE_COINS])
	_double_btn.visible = not fall and _double_amount > 0
	_double_btn.disabled = false
	_double_btn.text = Loc.t("ads.double_coins", [_double_amount]) if _double_amount > 0 else ""
	_again_btn.text = Loc.t("journey.replay")
	_again_btn.visible = not fall
	_levels_btn.text = Loc.t("journey.levels")
	_save_note.text = Loc.t("journey.save_error")
	_save_note.visible = not bool(_result.get("saved", true))
	_queue_layout()


func _gui_input(event: InputEvent) -> void:
	if not is_open() or mode == "fall" or _star_clock >= 2.5:
		return
	var tap := false
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if tap:
		_star_clock = 10.0


func _process(delta: float) -> void:
	super._process(delta)
	if not is_open():
		return
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	_star_clock = 10.0 if reduced else (_star_clock + delta)
	if mode == "fall":
		for i in 3:
			_stars[i].pop = 1.0
		queue_redraw()
		return
	# Stars pop in one after another, each with its objective row; newly
	# earned ones glow, chime a little higher each time and tap the phone.
	var fresh: Array = _result.get("new_stars", [])
	for i in 3:
		var local := _star_clock - 0.35 - float(i) * 0.42
		var k := clampf(local / 0.32, 0.0, 1.0)
		var overshoot := 1.0 + 0.22 * sin(k * PI)
		_stars[i].pop = k * overshoot if k < 1.0 else 1.0
		_rows[i].star.pop = _stars[i].pop
		if fresh.has(i):
			_stars[i].glow = clampf(1.0 - absf(local - 0.3) / 0.9, 0.0, 1.0)
			_rows[i].star.glow = _stars[i].glow
		if local > 0.0 and _sounded < i:
			_sounded = i
			if _stars[i].earned:
				Audio.play_sfx("perfect" if fresh.has(i) else "ui_click", 0.0, -5.0 if fresh.has(i) else -9.0, 1.0 + 0.12 * float(i))
				Audio.haptic("perfect" if fresh.has(i) else "ui")
				if i == 2 and int(_result.get("stars", 0)) == 3 and fresh.has(2):
					Audio.play_sfx("perfect_combo", 0.0, -6.0)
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
