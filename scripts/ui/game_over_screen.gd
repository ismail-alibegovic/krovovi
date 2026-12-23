class_name GameOverScreen
extends ModalOverlay
## Shown after the cat slips off the rooftops.

var _title: Label
var _subtitle: Label
var _score_caption: Label
var _score_value: Label
var _best_caption: Label
var _best_value: Label
var _record_chip: RecordChip
var _again_btn: SoftButton
var _menu_btn: SoftButton
var _score: int = 0
var _best: int = 0
var _new_record: bool = false
var _progress: Label
var _failure_reason := ""
var _jumps := 0
var _total := 12
var _perfects := 0
var _coins := 0
var _coin_line: Label
var _share_btn: SoftButton
var _double_btn: SoftButton
var _lab_btn: SoftButton
var _revive_btn: SoftButton
var _variant_btn: SoftButton
var _ad_status: Label
var _assisted := false
var _double_amount := 0
var _escape_route := ""
## Label of the "back" button; Journey runs return to the level list.
var menu_label_key := "gameover.menu"


func _init() -> void:
	_accent = UiTokens.ACCENT_TERRACOTTA.lerp(UiTokens.ACCENT_SUNSET, 0.28)
	_max_width = 540.0
	_y_offset = 0.0


func _build_content() -> void:
	add_spacer(10)
	_title = add_title("Down you go", 52, UiTokens.INK_IVORY)
	_subtitle = add_subtitle("The rooftops are still waiting.", 22)
	add_spacer(4)
	_record_chip = RecordChip.new()
	content.add_child(_record_chip)
	add_spacer(2)
	var box := add_inset(Color(0.055, 0.082, 0.145, 0.62))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	_score_caption = Typo.label("SCORE", Typo.with_spacing(Typo.ui_medium(), 2.5), 18, UiTokens.ACCENT_SUNSET)
	left.add_child(_score_caption)
	_score_value = Typo.label("0", Typo.ui_semibold(), 78, UiTokens.INK_IVORY)
	left.add_child(_score_value)
	var vline := ColorRect.new()
	vline.color = Pal.with_alpha(UiTokens.INK_IVORY, 0.14)
	vline.custom_minimum_size = Vector2(1.5, 0)
	row.add_child(vline)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	row.add_child(right)
	_best_caption = Typo.label("BEST", Typo.with_spacing(Typo.ui_medium(), 2.5), 18, UiTokens.INK_MUTED)
	right.add_child(_best_caption)
	_best_value = Typo.label("0", Typo.ui_semibold(), 52, UiTokens.ACCENT_SUNSET)
	right.add_child(_best_value)
	add_spacer(6)
	_progress = Typo.label("", Typo.ui_medium(), 21, UiTokens.INK_SECONDARY)
	content.add_child(_progress)
	_coin_line = add_caption("", 20, UiTokens.ACCENT_SUNSET)
	add_spacer(6)
	_again_btn = add_button("Play again", SoftButton.Kind.PRIMARY, "play_again", 82.0, 29, "ui_confirm")
	_again_btn.lead_icon = "refresh"
	_variant_btn = add_button("", SoftButton.Kind.SECONDARY, "switch_escape_variant", 56.0, 21, "ui_confirm")
	_variant_btn.hide()
	_double_btn = add_button("", SoftButton.Kind.SECONDARY, "double_coins", 60.0, 23)
	_double_btn.hide()
	_share_btn = add_button("Share", SoftButton.Kind.SUBTLE, "share", 58.0, 23)
	_share_btn.hide()
	_lab_btn = add_button(Loc.t("ads.lab.entry"), SoftButton.Kind.GHOST, "ad_lab", 52.0, 21)
	_lab_btn.hide()
	_revive_btn = add_button("", SoftButton.Kind.SECONDARY, "revive", 60.0, 23)
	_revive_btn.hide()
	_ad_status = add_caption("")
	_ad_status.hide()
	_menu_btn = add_button("Main menu", SoftButton.Kind.SUBTLE, "menu", 68.0, 25)
	add_spacer(4)


func show_result(score: int, best: int, new_record: bool, jumps: int = 0, total: int = 12, perfects: int = 0, failure_reason: String = "", coins_earned: int = 0, shareable: bool = false, assisted_run: bool = false) -> void:
	_coins = coins_earned
	_double_amount = 0
	_assisted = assisted_run
	_escape_route = ""
	_variant_btn.hide()
	show_offer(false)
	show_double_offer(0)
	_share_btn.visible = shareable
	_jumps = jumps
	_total = total
	_perfects = perfects
	_failure_reason = failure_reason
	_score = score
	_best = best
	_new_record = new_record
	_score_value.text = str(score)
	_best_value.text = str(best)
	_record_chip.visible = new_record
	_record_chip.set_text(Loc.t("gameover.new_record"))
	refresh_texts()
	open()


func show_escape_variant_switch(current_route: String) -> void:
	_escape_route = current_route
	_variant_btn.visible = EscapeRules.is_escape_route(current_route)
	if _variant_btn.visible:
		_variant_btn.text = Loc.t("escape.switch.to_flow" if current_route == EscapeRules.ROUTE_RUSH else "escape.switch.to_rush")
	_layout_card.call_deferred()


func show_offer(available: bool) -> void:
	_revive_btn.visible = available
	_revive_btn.disabled = false
	_ad_status.visible = available or _assisted
	_ad_status.text = Loc.t("ads.assisted" if _assisted else "ads.practice_hint")
	_layout_card.call_deferred()


func show_double_offer(amount: int) -> void:
	_double_amount = amount
	_double_btn.visible = amount > 0
	_double_btn.disabled = false
	_double_btn.text = Loc.t("ads.double_coins", [amount]) if amount > 0 else ""
	_layout_card.call_deferred()


func offer_status(key: String, locked: bool) -> void:
	_ad_status.visible = true
	_ad_status.text = Loc.t(key)
	_revive_btn.disabled = locked
	_double_btn.disabled = locked
	_layout_card.call_deferred()


func refresh_texts() -> void:
	var known_reason := _failure_reason in ["too_short", "too_far", "missed_edge", "roof_collapsed"]
	_title.text = Loc.t("failure." + _failure_reason) if known_reason else Loc.t("gameover.title")
	_subtitle.text = Loc.t("failure.hint." + _failure_reason) if known_reason else Loc.t("gameover.subtitle")
	_progress.text = Loc.t("result.endless_progress", [_jumps, _perfects]) if _total == 0 else Loc.t("result.progress", [_jumps, _total, _perfects])
	_coin_line.visible = _coins > 0
	_coin_line.text = Loc.t("collection.result", [_coins])
	_score_caption.text = Loc.t("gameover.score").to_upper()
	_best_caption.text = Loc.t("gameover.best").to_upper()
	_record_chip.set_text(Loc.t("gameover.new_record"))
	_again_btn.text = Loc.t("gameover.play_again")
	_again_btn.tooltip_text = Loc.t("a11y.play_again")
	if _variant_btn != null and EscapeRules.is_escape_route(_escape_route):
		_variant_btn.text = Loc.t("escape.switch.to_flow" if _escape_route == EscapeRules.ROUTE_RUSH else "escape.switch.to_rush")
	_share_btn.text = Loc.t("share.menu")
	_lab_btn.text = Loc.t("ads.lab.entry")
	_revive_btn.text = Loc.t("ads.continue_video" if Monetization.is_live_commerce() else "ads.test_continue")
	if _double_amount > 0:
		_double_btn.text = Loc.t("ads.double_coins", [_double_amount])
	_menu_btn.text = Loc.t(menu_label_key)
	_menu_btn.tooltip_text = Loc.t("a11y.menu")
	_layout_card.call_deferred()


func show_ad_lab(enabled: bool) -> void:
	_lab_btn.visible = enabled
	_layout_card.call_deferred()
