class_name DailyRewardScreen
extends ModalOverlay
## Festive 7-day check-in calendar modal with streak progress rail, illustrated
## coin stacks, full-width Day 7 Ottoman Gold scarf grand-prize showcase, and
## optional 2x rewarded video.

signal double_requested(day_id: int)
signal claimed(coins: int)

var _badge: Label
var _title: Label
var _subtitle: Label
var _rail: StreakRail
var _grid: DailyGrid
var _claim_btn: SoftButton
var _double_btn: SoftButton
var _status_lbl: Label
var _close_btn: SoftButton
var _pending := false
var _t := 0.0


func _init() -> void:
	_accent = UiTokens.ACCENT_SUNSET
	_max_width = 620.0
	_pad_x = 28.0
	_pad_top = 42.0
	_pad_bottom = 26.0


func _build_content() -> void:
	_badge = add_caption(Loc.t("daily_gift.badge"), 15, UiTokens.ACCENT_SUNSET)
	_title = add_title("", 40, UiTokens.INK_IVORY)
	_subtitle = add_subtitle("", 18, UiTokens.INK_SECONDARY)
	add_spacer(4)
	_rail = StreakRail.new()
	_rail.custom_minimum_size = Vector2(0, 32)
	content.add_child(_rail)
	add_spacer(2)
	_grid = DailyGrid.new()
	_grid.custom_minimum_size = Vector2(0, 344)
	content.add_child(_grid)
	add_spacer(8)
	_claim_btn = add_button("", SoftButton.Kind.PRIMARY, "claim", 68.0, 24, "ui_confirm")
	_claim_btn.corner_radius_override = 20
	_double_btn = add_button("", SoftButton.Kind.SECONDARY, "double", 58.0, 21)
	_double_btn.corner_radius_override = 18
	_status_lbl = add_caption("", 17, UiTokens.ACCENT_SUNSET)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_labels.append(_status_lbl)
	_status_lbl.hide()
	_close_btn = add_button("", SoftButton.Kind.SECONDARY, "close", 56.0, 21)
	_close_btn.corner_radius_override = 18
	action.connect(_on_action)


func show_gift() -> void:
	get_viewport().gui_release_focus()
	_pending = false
	_status_lbl.text = ""
	_status_lbl.hide()
	open()


func set_feedback(key: String, args: Array = [], pending: bool = false) -> void:
	_pending = pending
	_status_lbl.text = Loc.t(key, args)
	_status_lbl.visible = not _status_lbl.text.is_empty()
	refresh_texts()


func _on_action(id: String) -> void:
	if id == "close":
		close()
		return
	if _pending:
		return
	var now := int(Time.get_unix_time_from_system())
	if id == "claim":
		var res := DailyRewards.claim(Collection.ledger, now)
		if bool(res.ok):
			Collection.changed.emit()
			Audio.play_coin_gain()
			Audio.haptic("perfect")
			claimed.emit(int(res.coins))
			if str(res.bonus_item) != "":
				set_feedback("daily_gift.claimed_grand", [int(res.coins)])
			else:
				set_feedback("daily_gift.claimed", [int(res.coins)])
		else:
			set_feedback("daily_gift.already")
	elif id == "double":
		var st := DailyRewards.status(Collection.ledger, now)
		if bool(st.can_double):
			double_requested.emit(int(st.today))


func _process(delta: float) -> void:
	super._process(delta)
	if is_open() and not UiTokens.reduced_motion():
		_t += delta
		if is_instance_valid(_grid):
			_grid.time = _t
			_grid.queue_redraw()


func refresh_texts() -> void:
	if _title == null:
		return
	var st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
	_badge.text = Loc.t("daily_gift.badge")
	_title.text = Loc.t("daily_gift.title")
	_subtitle.text = Loc.t("daily_gift.subtitle")
	_rail.active_day = int(st.day_index)
	_rail.claimed_today = bool(st.claimed_today)
	_rail.queue_redraw()
	_grid.active_day = int(st.day_index)
	_grid.claimed_today = bool(st.claimed_today)
	_grid.queue_redraw()
	var can_claim := bool(st.can_claim)
	var can_double := bool(st.can_double) and Monetization.can_offer_reward("daily_double")
	_claim_btn.visible = can_claim
	_claim_btn.disabled = _pending or not can_claim
	_claim_btn.text = Loc.t("daily_gift.claim_btn", [int(st.coins)])
	_double_btn.visible = can_double
	_double_btn.disabled = _pending
	_double_btn.text = Loc.t("daily_gift.double_btn", [int(st.coins)])
	_close_btn.text = Loc.t("collection.back")
	_queue_layout()


# ---------------------------------------------------------------------------
# Streak Progress Rail (Days 1 → 7)
# ---------------------------------------------------------------------------
class StreakRail:
	extends Control
	var active_day := 1
	var claimed_today := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var cy := size.y * 0.5
		var pad := 22.0
		var span := maxf(40.0, w - pad * 2.0)
		var completed := active_day if claimed_today else maxi(0, active_day - 1)
		# Base track
		draw_line(Vector2(pad, cy), Vector2(w - pad, cy), Pal.with_alpha(UiTokens.INK_IVORY, 0.14), 3.0, true)
		if completed > 0:
			var reach_x := pad + span * (float(mini(completed, 7) - 1) / 6.0)
			if completed > 1:
				draw_line(Vector2(pad, cy), Vector2(reach_x, cy), Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.78), 3.0, true)
		for i in 7:
			var day_num := i + 1
			var px := pad + span * (float(i) / 6.0)
			var c := Vector2(px, cy)
			var is_past := day_num < active_day or (day_num == active_day and claimed_today)
			var is_current := day_num == active_day and not claimed_today
			if is_current:
				draw_circle(c, 11.0, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.24))
				draw_circle(c, 6.5, UiTokens.ACCENT_SUNSET)
				draw_circle(c, 2.5, UiTokens.INK_IVORY)
			elif is_past:
				draw_circle(c, 7.0, UiTokens.STATE_SUCCESS)
				draw_polyline(PackedVector2Array([c + Vector2(-3.2, 0), c + Vector2(-0.6, 2.6), c + Vector2(3.6, -2.6)]), UiTokens.BG_MIDNIGHT, 1.8, true)
			elif day_num == 7:
				draw_circle(c, 8.5, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.18))
				UiDraw.star(self, c, 6.0, UiTokens.ACCENT_SUNSET)
			else:
				draw_circle(c, 5.0, UiTokens.SURFACE_ELEVATED)
				draw_arc(c, 5.0, 0.0, TAU, 16, UiTokens.BORDER_MEDIUM, 1.2, true)


# ---------------------------------------------------------------------------
# Symmetrical 3x2 Calendar + Full-Width Day 7 Grand Prize Banner
# ---------------------------------------------------------------------------
class DailyGrid:
	extends Control
	var active_day := 1
	var claimed_today := false
	var time := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var gap := 10.0
		var cell_w := (w - gap * 2.0) / 3.0
		var cell_h := 106.0
		var f_day := Typo.ui_semibold()
		var f_val := Typo.display(700.0, 50.0, 20.0, 0.0)
		var f_sub := Typo.ui_medium()
		var pulse := 0.5 if UiTokens.reduced_motion() else (0.5 + 0.5 * sin(time * 2.8))

		# Days 1..6 in a crisp symmetrical 3x2 grid
		for i in 6:
			var entry: Dictionary = DailyRewards.REWARDS[i]
			var day_num := i + 1
			var col := i % 3
			var row := i / 3
			var rect := Rect2(float(col) * (cell_w + gap), float(row) * (cell_h + gap) + 2.0, cell_w, cell_h)
			var is_past := day_num < active_day or (day_num == active_day and claimed_today)
			var is_current := day_num == active_day and not claimed_today

			var bg := Pal.mix(UiTokens.SURFACE_ELEVATED, UiTokens.ACCENT_SUNSET, 0.16) if is_current else (Pal.mix(UiTokens.SURFACE_TWILIGHT, UiTokens.STATE_SUCCESS, 0.10) if is_past else Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.90))
			var border := UiTokens.ACCENT_SUNSET if is_current else (Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.48) if is_past else UiTokens.BORDER_SUBTLE)
			UiDraw.round_rect(self, rect, 18, bg, border, 2 if is_current else 1)

			if is_current:
				UiTokens.draw_radial_fan(self, rect.get_center(), rect.size.x * 0.62, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.18 + 0.08 * pulse), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), rect.end.y, 24)
				UiDraw.sparkle(self, Vector2(rect.end.x - 16.0, rect.position.y + 16.0), 5.5 + 1.5 * pulse, UiTokens.ACCENT_SUNSET)

			# Day caption
			var d_text := Loc.t("daily_gift.day", [day_num])
			var d_col := UiTokens.ACCENT_SUNSET if is_current else (UiTokens.STATE_SUCCESS if is_past else UiTokens.INK_MUTED)
			draw_string(f_day, Vector2(rect.position.x, rect.position.y + 22.0), d_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, d_col)

			# Center art: checkmark medallion (past) or illustrated coin stack (upcoming/current)
			var mid := Vector2(rect.get_center().x, rect.position.y + 52.0)
			if is_past:
				draw_circle(mid, 16.0, Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.22))
				draw_arc(mid, 15.5, 0.0, TAU, 24, Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.65), 1.6, true)
				draw_polyline(PackedVector2Array([mid + Vector2(-6.5, 0.5), mid + Vector2(-1.5, 5.5), mid + Vector2(7.5, -5.5)]), UiTokens.STATE_SUCCESS, 2.8, true)
				draw_string(f_day, Vector2(rect.position.x, rect.end.y - 12.0), Loc.t("daily_gift.claimed_tag"), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, UiTokens.STATE_SUCCESS)
			else:
				var stack_n := 1 if day_num <= 2 else (2 if day_num <= 4 else 3)
				_draw_coin_stack(mid + Vector2(-26.0, 2.0), stack_n, 1.0 if is_current else 0.85)
				draw_string(f_val, Vector2(mid.x - 6.0, mid.y + 10.0), "+%d" % int(entry.coins), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x * 0.58, 24, UiTokens.INK_IVORY)
				draw_string(f_sub, Vector2(rect.position.x, rect.end.y - 12.0), Loc.t("daily_gift.coins_short"), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, UiTokens.ACCENT_SUNSET if is_current else UiTokens.INK_MUTED)

		# Day 7: Full-width Featured Grand Reward Banner Card!
		var d7_entry: Dictionary = DailyRewards.REWARDS[6]
		var d7_y := (cell_h + gap) * 2.0 + 4.0
		var d7_h := 112.0
		var d7 := Rect2(0.0, d7_y, w, d7_h)
		var d7_past := 7 < active_day or (active_day == 7 and claimed_today)
		var d7_current := active_day == 7 and not claimed_today

		var d7_bg := Pal.mix(UiTokens.SURFACE_ELEVATED, UiTokens.ACCENT_SUNSET, 0.22 if d7_current else 0.10)
		if d7_past:
			d7_bg = Pal.mix(UiTokens.SURFACE_TWILIGHT, UiTokens.STATE_SUCCESS, 0.12)
		var d7_border := UiTokens.STATE_SUCCESS if d7_past else UiTokens.ACCENT_SUNSET
		UiDraw.round_rect(self, d7, 20, d7_bg, Pal.with_alpha(d7_border, 0.90 if d7_current else 0.58), 2)
		# Radiant golden studio spotlight behind the Ottoman Gold scarf
		UiTokens.draw_radial_fan(self, Vector2(d7.position.x + 86.0, d7.get_center().y), 112.0, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.24 + 0.08 * pulse), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), d7.end.y, 28)
		draw_line(Vector2(d7.position.x + 22.0, d7.position.y + 1.5), Vector2(d7.end.x - 22.0, d7.position.y + 1.5), Pal.with_alpha(UiTokens.INK_IVORY, 0.36), 1.5, true)

		# Left art showcase: actual illustrated Ottoman Gold Scarf!
		var gold_cols: Array = CollectionCatalog.SCARVES["gold"].colors
		var scarf_box := Rect2(d7.position.x + 14.0, d7.position.y + 12.0, 128.0, d7_h - 24.0)
		UiDraw.round_rect(self, scarf_box, 14, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.62), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.32), 1)
		CollectionScreen.draw_scarf_art(self, scarf_box.get_center() + Vector2(-4.0, -4.0), 104.0, gold_cols)
		UiDraw.sparkle(self, scarf_box.position + Vector2(16.0, 18.0), 6.0, UiTokens.ACCENT_SUNSET)
		UiDraw.sparkle(self, scarf_box.end + Vector2(-16.0, -18.0), 5.0, UiTokens.INK_IVORY)

		# Right reward typography & tag
		var tx := scarf_box.end.x + 18.0
		var tw := maxf(80.0, d7.end.x - tx - 16.0)
		var d7_lbl := Loc.t("daily_gift.day", [7]).to_upper()
		draw_string(Typo.with_spacing(f_day, 2.0), Vector2(tx, d7.position.y + 30.0), d7_lbl, HORIZONTAL_ALIGNMENT_LEFT, tw, 13, UiTokens.STATE_SUCCESS if d7_past else UiTokens.ACCENT_SUNSET)

		if d7_past:
			draw_string(Typo.heading_soft(), Vector2(tx, d7.position.y + 66.0), Loc.t("daily_gift.claimed_tag"), HORIZONTAL_ALIGNMENT_LEFT, tw, 28, UiTokens.STATE_SUCCESS)
		else:
			_draw_coin_stack(Vector2(tx + 12.0, d7.position.y + 56.0), 3, 1.0)
			draw_string(f_val, Vector2(tx + 34.0, d7.position.y + 66.0), "+%d %s" % [int(d7_entry.coins), Loc.t("daily_gift.coins_short")], HORIZONTAL_ALIGNMENT_LEFT, tw - 34.0, 26, UiTokens.INK_IVORY)

		# Ottoman Gold scarf badge pill
		var tag_txt := Loc.t("daily_gift.grand_tag")
		var tag_w := minf(tw, f_day.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0)
		var tag_r := Rect2(tx, d7.end.y - 34.0, tag_w, 24.0)
		UiDraw.round_rect(self, tag_r, 12, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.18), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.52), 1)
		draw_string(f_day, Vector2(tag_r.position.x, tag_r.position.y + Typo.baseline(f_day, 13, 24.0)), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w, 13, UiTokens.ACCENT_SUNSET)

	func _draw_coin_stack(c: Vector2, count: int, alpha: float) -> void:
		for k in count:
			var p := c + Vector2(float(k - 1) * 4.0 if count > 1 else 0.0, -float(k) * 5.0 + float(count - 1) * 2.5)
			draw_circle(p + Vector2(0, 1.5), 10.5, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.50 * alpha))
			draw_circle(p, 10.0, Pal.with_alpha(UiTokens.ACCENT_SUNSET, alpha))
			draw_circle(p, 6.8, Pal.with_alpha(Pal.mix(UiTokens.ACCENT_SUNSET, UiTokens.INK_IVORY, 0.45), alpha))
			draw_circle(p, 3.0, Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.85 * alpha))
