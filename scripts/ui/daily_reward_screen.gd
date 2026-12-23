class_name DailyRewardScreen
extends ModalOverlay
## 7-day check-in calendar modal with free daily claim and optional 2x rewarded video.

signal double_requested(day_id: int)
signal claimed(coins: int)

var _title: Label
var _subtitle: Label
var _grid: DailyGrid
var _claim_btn: SoftButton
var _double_btn: SoftButton
var _status_lbl: Label
var _close_btn: SoftButton
var _pending := false


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 610.0
	_pad_x = 32.0
	_pad_top = 44.0
	_pad_bottom = 28.0


func _build_content() -> void:
	add_caption(Loc.t("daily_gift.badge"), 17, Pal.AMBER)
	_title = add_title("", 44, Pal.CREAM)
	_subtitle = add_subtitle("", 21)
	add_spacer(6)
	_grid = DailyGrid.new()
	_grid.custom_minimum_size = Vector2(0, 232)
	content.add_child(_grid)
	add_spacer(6)
	_claim_btn = add_button("", SoftButton.Kind.PRIMARY, "claim", 74.0, 27, "ui_confirm")
	_double_btn = add_button("", SoftButton.Kind.SECONDARY, "double", 64.0, 23)
	_status_lbl = add_caption("", 19, Pal.AMBER)
	_status_lbl.hide()
	_close_btn = add_button("", SoftButton.Kind.GHOST, "close", 56.0, 23)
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


func refresh_texts() -> void:
	if _title == null:
		return
	var st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
	_title.text = Loc.t("daily_gift.title")
	_subtitle.text = Loc.t("daily_gift.subtitle")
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


class DailyGrid:
	extends Control
	var active_day := 1
	var claimed_today := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var gap := 10.0
		var cell_w := (w - gap * 3.0) / 4.0
		var cell_h := 104.0
		var f_day := Typo.ui_medium()
		var f_val := Typo.ui_semibold()
		for i in 7:
			var entry: Dictionary = DailyRewards.REWARDS[i]
			var day_num := i + 1
			var rect: Rect2
			if i < 4:
				rect = Rect2(float(i) * (cell_w + gap), 4.0, cell_w, cell_h)
			else:
				var col := i - 4
				var wide_w := (w - gap * 2.0) / 3.0
				rect = Rect2(float(col) * (wide_w + gap), cell_h + 16.0, wide_w, cell_h)
			var is_past := day_num < active_day or (day_num == active_day and claimed_today)
			var is_current := day_num == active_day and not claimed_today
			var bg := Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.20) if is_current else (Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.90) if not is_past else Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.12))
			var border := UiTokens.ACCENT_SUNSET if is_current else (Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.45) if is_past else (Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.42) if day_num == 7 else UiTokens.BORDER_SUBTLE))
			UiDraw.round_rect(self, rect, 16, bg, border, 2 if is_current or day_num == 7 else 1)
			var d_text := Loc.t("daily_gift.day", [day_num])
			draw_string(f_day, Vector2(rect.position.x, rect.position.y + 26.0), d_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, UiTokens.ACCENT_SUNSET if is_current else (UiTokens.STATE_SUCCESS if is_past else UiTokens.INK_SECONDARY))
			if is_past:
				var ck := Vector2(rect.get_center().x, rect.position.y + 56.0)
				draw_circle(ck, 14.0, Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.22))
				draw_polyline(PackedVector2Array([ck + Vector2(-6, 0), ck + Vector2(-1, 5), ck + Vector2(7, -5)]), UiTokens.STATE_SUCCESS, 2.8, true)
			else:
				var val_text := "+%d" % int(entry.coins)
				draw_string(f_val, Vector2(rect.position.x, rect.position.y + 64.0), val_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 26, UiTokens.INK_IVORY)
			var footer := Loc.t("daily_gift.claimed_tag") if is_past else (Loc.t("daily_gift.grand_tag") if day_num == 7 else Loc.t("daily_gift.coins_short"))
			draw_string(f_day, Vector2(rect.position.x, rect.position.y + 92.0), footer, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, UiTokens.STATE_SUCCESS if is_past else (UiTokens.ACCENT_SUNSET if day_num == 7 else UiTokens.INK_MUTED))
