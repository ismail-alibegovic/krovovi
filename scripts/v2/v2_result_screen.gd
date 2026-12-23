class_name V2ResultScreen
extends ModalOverlay
## Fast, joyful result card for KROVOVI 2.0 levels.
##   - On Fall: clear failure title + actionable coaching tip ("Hold a little
##     longer" / "Release a little earlier" / "Aim for the warm center"),
##     progress summary, and instant free Retry as the primary action.
##   - On Complete: personalized cat-name celebration, 3 objective stars, run
##     highlights (Score, Peak Flow, Charms/Lanterns), newly earned keepsake
##     highlight, and immediate Next Level / Play Again buttons.

var level_id: String = ""
var mode: String = "complete"
var _summary: Dictionary = {}

var _caption: Label
var _title: Label
var _coach_note: Label
var _stars_box: HBoxContainer
var _inset_holder: Control
var _stars: Array[JourneyWidgets.StarIcon] = []
var _obj_rows: Array[JourneyWidgets.ObjectiveRow] = []
var _stats_line: Label
var _keepsake_banner: Label
var _primary_btn: SoftButton
var _replay_btn: SoftButton
var _chapter_btn: SoftButton


func _init() -> void:
	_accent = UiTokens.ACCENT_SUNSET
	_max_width = 500.0
	_pad_x = 30.0
	_pad_top = 34.0
	_pad_bottom = 26.0


func _build_content() -> void:
	_caption = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 2.2), 14, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(_caption)
	_title = add_title("", 38, UiTokens.INK_IVORY)
	_coach_note = add_subtitle("", 19, Pal.with_alpha(UiTokens.INK_IVORY, 0.90))

	_stars_box = HBoxContainer.new()
	_stars_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_box.add_theme_constant_override("separation", 14)
	content.add_child(_stars_box)
	for _i in 3:
		var si := JourneyWidgets.StarIcon.new(38.0)
		_stars_box.add_child(si)
		_stars.append(si)

	var inset := add_inset(Color(0.05, 0.08, 0.14, 0.55))
	_inset_holder = inset.get_parent() as Control
	for _i in 3:
		var r := JourneyWidgets.ObjectiveRow.new()
		inset.add_child(r)
		_obj_rows.append(r)

	_stats_line = Typo.label("", Typo.ui_medium(), 17, UiTokens.INK_SECONDARY, HORIZONTAL_ALIGNMENT_CENTER)
	_stats_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_labels.append(_stats_line)
	content.add_child(_stats_line)

	_keepsake_banner = Typo.label("", Typo.ui_semibold(), 18, Color("ffd97d"), HORIZONTAL_ALIGNMENT_CENTER)
	_keepsake_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_labels.append(_keepsake_banner)
	content.add_child(_keepsake_banner)

	add_spacer(4)
	_primary_btn = add_button("", SoftButton.Kind.PRIMARY, "primary", 72.0, 26)
	_replay_btn = add_button("", SoftButton.Kind.SECONDARY, "replay", 58.0, 21)
	_chapter_btn = add_button("", SoftButton.Kind.SUBTLE, "chapter", 52.0, 19)

	Loc.language_changed.connect(func(_l: String) -> void:
		if _title != null and is_open():
			refresh_texts()
	)


func show_complete(summary: Dictionary) -> void:
	mode = "complete"
	_summary = summary.duplicate(true)
	level_id = str(summary.get("level_id", ""))
	open()


func show_fall(summary: Dictionary) -> void:
	mode = "fall"
	_summary = summary.duplicate(true)
	level_id = str(summary.get("level_id", ""))
	open()


func refresh_texts() -> void:
	if _title == null:
		return
	var lv := V2Catalog.level(level_id)
	var v2_res: Dictionary = _summary.get("v2", {})
	var v2_run: Dictionary = _summary.get("v2_run", {})
	var cat_nm := str(v2_res.get("cat_name", Collection.v2_cat_name()))
	var jumps := int(_summary.get("jumps", 0))
	var total := int(_summary.get("total_jumps", lv.jump_count() if lv != null else 0))

	if mode == "complete":
		_stars_box.visible = true
		if _inset_holder != null:
			_inset_holder.visible = true
		var next_id := str(v2_res.get("next_level", ""))
		_caption.text = (lv.title() if lv != null else "").to_upper()
		_title.text = Loc.t("v2.result.complete_named", [cat_nm])
		_coach_note.text = Loc.t(lv.memory_key) if lv != null else ""
		_coach_note.visible = not _coach_note.text.is_empty()

		var met: Array = v2_res.get("met", [true, false, false])
		var mask := int(v2_res.get("star_mask", 1))
		for i in 3:
			_stars[i].visible = true
			_stars[i].earned = (mask & (1 << i)) != 0
			var obj: V2Objective = lv.objectives[i] if (lv != null and i < lv.objectives.size()) else null
			_obj_rows[i].visible = obj != null
			if obj != null:
				var hit := bool(met[i]) if i < met.size() else ((mask & (1 << i)) != 0)
				_obj_rows[i].set_objective(obj.describe(), hit)

		var parts: PackedStringArray = [
			Loc.t("v2.result.score_short", [int(_summary.get("score", 0))]),
			Loc.t("v2.result.flow_short", [int(v2_run.get("peak_flow_streak", 0))]),
		]
		if int(v2_run.get("collectibles_total", 0)) > 0:
			parts.append(Loc.t("v2.hud.collect", [int(v2_run.get("collectibles", 0)), int(v2_run.get("collectibles_total", 0))]))
		if int(v2_run.get("lanterns_total", 0)) > 0:
			parts.append(Loc.t("v2.hud.lanterns", [int(v2_run.get("lanterns_lit", 0)), int(v2_run.get("lanterns_total", 0))]))
		_stats_line.text = "  ·  ".join(parts)
		_stats_line.visible = true

		var new_ks := str(v2_res.get("new_keepsake", ""))
		if not new_ks.is_empty():
			_keepsake_banner.text = Loc.t("v2.result.new_keepsake", [Loc.t("v2.keepsake." + new_ks)])
			_keepsake_banner.visible = true
		elif lv != null and lv.sebilj_finale:
			_keepsake_banner.text = Loc.t("v2.result.chapter_finale", [cat_nm])
			_keepsake_banner.visible = true
		else:
			_keepsake_banner.visible = false

		if not next_id.is_empty():
			_primary_btn.text = Loc.t("journey.next")
			_primary_btn.lead_icon = "play"
			_primary_btn.set_meta("v2_action", "next")
		else:
			_primary_btn.text = Loc.t("v2.result.play_again")
			_primary_btn.lead_icon = "refresh"
			_primary_btn.set_meta("v2_action", "replay")
		_replay_btn.visible = not next_id.is_empty()
		_replay_btn.text = Loc.t("v2.result.play_again")
		_replay_btn.lead_icon = "refresh"
		_chapter_btn.text = Loc.t("v2.result.chapter")
	else:
		_stars_box.visible = false
		if _inset_holder != null:
			_inset_holder.visible = false
		var reason := str(_summary.get("failure_reason", "too_short"))
		_caption.text = (lv.title() if lv != null else "").to_upper()
		_title.text = Loc.t("failure." + reason)
		_coach_note.text = Loc.t("v2.coach." + reason)
		_coach_note.visible = true
		for i in 3:
			_stars[i].visible = false
			_obj_rows[i].visible = false
		_stats_line.text = Loc.t("result.progress", [jumps, total, int(_summary.get("perfects", 0))])
		_stats_line.visible = true
		_keepsake_banner.visible = false
		_primary_btn.text = Loc.t("v2.result.instant_retry")
		_primary_btn.lead_icon = "refresh"
		_primary_btn.set_meta("v2_action", "replay")
		_replay_btn.visible = false
		_chapter_btn.text = Loc.t("v2.result.chapter")

	_queue_layout()


func resolved_primary_action() -> String:
	return str(_primary_btn.get_meta("v2_action", "replay"))
