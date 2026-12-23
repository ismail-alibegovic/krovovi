class_name CompletionScreen
extends ModalOverlay
## Shown when all 12 jumps of the dusk route have been landed.

var _title: Label
var _subtitle: Label
var _score_caption: Label
var _score_value: Label
var _best_caption: Label
var _best_value: Label
var _perfect_label: Label
var _progress_label: Label
var _route_id := "main"
var _record_chip: RecordChip
var _again_btn: SoftButton
var _menu_btn: SoftButton
var _perfects: int = 0
var _total: int = 12
var _t: float = 0.0

var _coin_line: Label
var _share_btn: SoftButton
var _double_btn: SoftButton
var _lab_btn: SoftButton
var _ad_status: Label
var _coins := 0
var _double_amount := 0


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 556.0


func _build_content() -> void:
	add_spacer(10)
	_title = add_title("Route complete", 58, Pal.CREAM)
	_subtitle = add_subtitle("The old tower is yours tonight.", 23)
	add_spacer(4)
	_record_chip = RecordChip.new()
	content.add_child(_record_chip)
	add_spacer(2)
	var box := add_inset(Color(0.05, 0.07, 0.13, 0.4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	_score_caption = Typo.label("SCORE", Typo.with_spacing(Typo.ui_medium(), 2.5), 19, Pal.with_alpha(Pal.AMBER, 0.92))
	left.add_child(_score_caption)
	_score_value = Typo.label("0", Typo.ui_semibold(), 82, Pal.CREAM)
	left.add_child(_score_value)
	var vline := ColorRect.new()
	vline.color = Pal.with_alpha(Pal.CREAM, 0.12)
	vline.custom_minimum_size = Vector2(1.5, 0)
	row.add_child(vline)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	row.add_child(right)
	_best_caption = Typo.label("BEST", Typo.with_spacing(Typo.ui_medium(), 2.5), 19, Pal.with_alpha(Pal.CREAM, 0.62))
	right.add_child(_best_caption)
	_best_value = Typo.label("0", Typo.ui_semibold(), 54, Pal.AMBER)
	right.add_child(_best_value)
	add_spacer(6)
	_perfect_label = Typo.label("", Typo.ui_medium(), 24, Pal.with_alpha(Pal.CREAM, 0.9))
	content.add_child(_perfect_label)
	_progress_label = Typo.label("", Typo.ui_medium(), 21, Pal.with_alpha(Pal.CREAM, 0.84))
	content.add_child(_progress_label)
	_coin_line = add_caption("")
	add_spacer(6)
	_again_btn = add_button("Play again", SoftButton.Kind.PRIMARY, "play_again", 84.0, 31, "ui_confirm")
	_double_btn = add_button("", SoftButton.Kind.SECONDARY, "double_coins", 62.0, 24)
	_double_btn.hide()
	_ad_status = add_caption("")
	_ad_status.hide()
	_share_btn = add_button("Share", SoftButton.Kind.SECONDARY, "share", 62.0, 25)
	_share_btn.hide()
	_lab_btn = add_button(Loc.t("ads.lab.entry"), SoftButton.Kind.SECONDARY, "ad_lab", 54.0, 22)
	_lab_btn.hide()
	_menu_btn = add_button("Main menu", SoftButton.Kind.SECONDARY, "menu", 76.0, 28)
	add_spacer(6)


func show_result(score: int, best: int, perfects: int, total_jumps: int, new_record: bool, route_id: String = "main", earned: int = 0, shareable: bool = false) -> void:
	_route_id = route_id
	_coins = earned
	_double_amount = 0
	show_double_offer(0)
	_ad_status.hide()
	_share_btn.visible = shareable
	_perfects = perfects
	_total = total_jumps
	_score_value.text = str(score)
	_best_value.text = str(best)
	_record_chip.visible = new_record
	_perfect_label.text = Loc.t("complete.perfects", [perfects, total_jumps])
	refresh_texts()
	open()


func show_double_offer(amount: int) -> void:
	_double_amount = amount
	_double_btn.visible = amount > 0
	_double_btn.disabled = false
	_double_btn.text = Loc.t("ads.double_coins", [amount]) if amount > 0 else ""
	_layout_card.call_deferred()


func offer_status(key: String, locked: bool) -> void:
	_ad_status.visible = true
	_ad_status.text = Loc.t(key)
	_double_btn.disabled = locked
	_layout_card.call_deferred()


func refresh_texts() -> void:
	_title.text = Loc.t("complete.title")
	_subtitle.text = Loc.t("challenge.complete" if _route_id in ["daily", "weekly"] else ("complete.bonus_subtitle" if _route_id == "bonus" else "complete.main_subtitle"))
	_progress_label.text = Loc.t("result.roofs", [_total, _total])
	_score_caption.text = Loc.t("complete.score").to_upper()
	_best_caption.text = Loc.t("complete.best").to_upper()
	_perfect_label.text = Loc.t("complete.perfects", [_perfects, _total])
	_record_chip.set_text(Loc.t("complete.new_record"))
	_again_btn.text = Loc.t("complete.play_again")
	_again_btn.tooltip_text = Loc.t("a11y.play_again")
	_coin_line.visible = _coins > 0
	_coin_line.text = Loc.t("collection.result", [_coins])
	_share_btn.text = Loc.t("share.menu")
	_lab_btn.text = Loc.t("ads.lab.entry")
	if _double_amount > 0:
		_double_btn.text = Loc.t("ads.double_coins", [_double_amount])
	_menu_btn.text = Loc.t("complete.menu")
	_menu_btn.tooltip_text = Loc.t("a11y.menu")
	_layout_card.call_deferred()


func _process(delta: float) -> void:
	super._process(delta)
	if is_open() and not UiTokens.reduced_motion():
		_t += delta
		queue_redraw()


func _draw() -> void:
	super._draw()
	if not is_open() or card == null or UiTokens.reduced_motion():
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
		UiDraw.sparkle(self, Vector2(px, py), (7.0 + 5.0 * (i % 3)) * tw * clampf(_appear, 0.0, 1.0), Pal.with_alpha(UiTokens.ACCENT_SUNSET if i % 2 == 0 else UiTokens.INK_IVORY, 0.75 * tw * _appear))


func show_ad_lab(enabled: bool) -> void:
	_lab_btn.visible = enabled
	_layout_card.call_deferred()
