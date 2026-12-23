class_name V2HudBar
extends Control
## Compact gameplay HUD overlay for KROVOVI 2.0 levels:
##   - Top center: level title, jump progress dots, live objective chips,
##     and compact Roof Flow momentum pill (visible cleanly without hiding score)
##   - Lower thumb zone (only on branching steps): one-thumb [ Safe | Risk ★ ]
##     target toggle pill so switching branches never misfires a jump.

signal branch_chosen(use_alt: bool)

var _snapshot: Dictionary = {}
var _title_font: Font
var _chip_font: Font
var _t := 0.0

var _branch_bar: HBoxContainer
var _safe_btn: SoftButton
var _risk_btn: SoftButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_font = Typo.heading_soft()
	_chip_font = Typo.ui_semibold()

	_branch_bar = HBoxContainer.new()
	_branch_bar.name = "V2BranchBar"
	_branch_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_branch_bar.add_theme_constant_override("separation", 12)
	_branch_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_branch_bar.visible = false
	add_child(_branch_bar)

	_safe_btn = SoftButton.new()
	_safe_btn.name = "V2BranchSafe"
	_safe_btn.kind = SoftButton.Kind.ON
	_safe_btn.font_size = 19
	_safe_btn.corner_radius_override = 18
	_safe_btn.custom_minimum_size = Vector2(156, 52)
	_safe_btn.pressed.connect(func() -> void: branch_chosen.emit(false))
	_branch_bar.add_child(_safe_btn)

	_risk_btn = SoftButton.new()
	_risk_btn.name = "V2BranchRisk"
	_risk_btn.kind = SoftButton.Kind.SUBTLE
	_risk_btn.font_size = 19
	_risk_btn.corner_radius_override = 18
	_risk_btn.custom_minimum_size = Vector2(168, 52)
	_risk_btn.pressed.connect(func() -> void: branch_chosen.emit(true))
	_branch_bar.add_child(_risk_btn)

	resized.connect(_layout_branch_bar)
	visible = false


func clear_v2() -> void:
	_snapshot.clear()
	_branch_bar.visible = false
	visible = false
	queue_redraw()


func update_state(snap: Dictionary, safe_top: float, safe_bottom: float) -> void:
	_snapshot = snap
	_snapshot["safe_top"] = safe_top
	_snapshot["safe_bottom"] = safe_bottom
	_snapshot["is_escape"] = false
	visible = snap.get("level") != null
	var branch_on := bool(snap.get("branch_active", false))
	var alt_sel := bool(snap.get("branch_alt", false))
	_branch_bar.visible = visible and branch_on
	if _branch_bar.visible:
		_safe_btn.text = str(snap.get("branch_primary_label", Loc.t("v2.branch.safe_btn")))
		_risk_btn.text = str(snap.get("branch_alt_label", Loc.t("v2.branch.risk_btn")))
		_safe_btn.kind = SoftButton.Kind.ON if not alt_sel else SoftButton.Kind.SUBTLE
		_risk_btn.kind = SoftButton.Kind.PRIMARY if alt_sel else SoftButton.Kind.SUBTLE
		_safe_btn.queue_redraw()
		_risk_btn.queue_redraw()
		_layout_branch_bar()
	queue_redraw()


func update_escape_state(snap: Dictionary, safe_top: float, safe_bottom: float) -> void:
	_snapshot = snap
	_snapshot["safe_top"] = safe_top
	_snapshot["safe_bottom"] = safe_bottom
	_snapshot["is_escape"] = bool(snap.get("active", false))
	_branch_bar.visible = false
	visible = bool(snap.get("active", false))
	queue_redraw()


func _layout_branch_bar() -> void:
	if _branch_bar == null or size.x < 10.0:
		return
	var sb := float(_snapshot.get("safe_bottom", 36.0))
	var bw := minf(size.x - 36.0, 372.0)
	_branch_bar.size = Vector2(bw, 56.0)
	_branch_bar.position = Vector2((size.x - bw) * 0.5, size.y - sb - 74.0)


func _process(delta: float) -> void:
	if not visible:
		return
	if not UiTokens.reduced_motion() and int(_snapshot.get("flow_tier", 0)) >= 3:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if size.x < 10.0:
		return
	var cx := size.x * 0.5
	var top := float(_snapshot.get("safe_top", 52.0))

	if bool(_snapshot.get("is_escape", false)):
		_draw_escape_header(cx, top)
		return

	var lv: V2Level = _snapshot.get("level")
	if lv == null:
		return

	# 1. Level title centered neatly between Score and Pause.
	var title := lv.title()
	var title_y := top + 20.0
	draw_string_outline(_title_font, Vector2(cx - 180.0, title_y), title, HORIZONTAL_ALIGNMENT_CENTER, 360.0, 24, 5, Pal.with_alpha(Pal.DEEP_NAVY, 0.85))
	draw_string(_title_font, Vector2(cx - 180.0, title_y), title, HORIZONTAL_ALIGNMENT_CENTER, 360.0, 24, Pal.CREAM)

	# 2. Compact jump progress dots.
	var total := maxi(1, int(_snapshot.get("total_jumps", 5)))
	var jumps := clampi(int(_snapshot.get("jumps", 0)), 0, total)
	var dot_gap := 14.0
	var span := float(total - 1) * dot_gap
	var dy := top + 34.0
	for i in total:
		var px := cx - span * 0.5 + float(i) * dot_gap
		var done := i < jumps
		var cur := i == jumps
		var r := 4.4 if cur else 3.0
		var col := Pal.AMBER if (done or cur) else Pal.with_alpha(Pal.CREAM, 0.30)
		draw_circle(Vector2(px, dy), r, col)
		if cur:
			draw_arc(Vector2(px, dy), r + 2.4, 0.0, TAU, 16, Pal.with_alpha(Pal.CREAM, 0.72), 1.4, true)

	# 3. Live non-trivial objective chips (objectives[1..2]).
	var chips: Array[Dictionary] = []
	for oi in range(1, lv.objectives.size()):
		var obj: V2Objective = lv.objectives[oi]
		var met := obj.is_live_met(_snapshot)
		var full_txt := ("★ " if met else "☆ ") + obj.chip_text(_snapshot)
		var tw := _chip_font.get_string_size(full_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		chips.append({"text": full_txt, "met": met, "w": maxf(96.0, tw + 26.0)})
	var chip_gap := 8.0
	var row_w := 0.0
	for ch in chips:
		row_w += float(ch.w)
	row_w += chip_gap * maxf(0.0, float(chips.size() - 1))
	var cur_x := cx - row_w * 0.5
	var chip_y := top + 46.0
	for ch in chips:
		var cw := float(ch.w)
		var met := bool(ch.met)
		var rect := Rect2(cur_x, chip_y, cw, 26.0)
		var bg := Color(0.24, 0.19, 0.12, 0.88) if met else Color(0.08, 0.11, 0.20, 0.78)
		var brd := Pal.AMBER if met else Pal.with_alpha(Pal.CREAM, 0.28)
		UiDraw.round_rect(self, rect, 13, bg, brd, 1.4)
		draw_string(_chip_font, Vector2(cur_x, chip_y + 18.0), str(ch.text), HORIZONTAL_ALIGNMENT_CENTER, cw, 14, Pal.AMBER if met else Pal.CREAM)
		cur_x += cw + chip_gap

	_draw_flow_pill(cx, top + 78.0)


func _draw_escape_header(cx: float, top: float) -> void:
	# Clean, restrained mode badge + roof counter + Roof Flow pill.
	# No giant countdown timer: warnings stay diegetic on the cracking rooftop!
	var is_rush := str(_snapshot.get("route_id", "")) == EscapeRules.ROUTE_RUSH
	var tag := Loc.t("escape.hud.rush" if is_rush else "escape.hud.flow").to_upper()
	var tw := _chip_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var pw := maxf(136.0, tw + 28.0)
	var accent := Color("f07a5c") if is_rush else Pal.AMBER
	var stage := int(_snapshot.get("stage", -1))
	var bg := Color(0.26, 0.10, 0.10, 0.88) if stage >= 2 else Color(0.08, 0.11, 0.20, 0.80)
	var brd := Color("f06a54") if stage >= 2 else Pal.with_alpha(accent, 0.65)
	UiDraw.round_rect(self, Rect2(cx - pw * 0.5, top + 2.0, pw, 26.0), 13, bg, brd, 1.4)
	draw_string(_chip_font, Vector2(cx - pw * 0.5, top + 20.0), tag, HORIZONTAL_ALIGNMENT_CENTER, pw, 13, accent)

	var jumps := int(_snapshot.get("jumps", 0))
	var roofs_txt := Loc.t("hud.endless_progress", [jumps])
	draw_string_outline(_chip_font, Vector2(cx - 110.0, top + 46.0), roofs_txt, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 15, 4, Pal.with_alpha(Pal.DEEP_NAVY, 0.80))
	draw_string(_chip_font, Vector2(cx - 110.0, top + 46.0), roofs_txt, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 15, Pal.with_alpha(Pal.CREAM, 0.86))

	_draw_flow_pill(cx, top + 54.0)


func _draw_flow_pill(cx: float, py: float) -> void:
	# Compact Roof Flow momentum pill (always legible, glows at tier >= 3).
	var tier := int(_snapshot.get("flow_tier", 0))
	var streak := int(_snapshot.get("flow_streak", 0))
	var ratio := float(_snapshot.get("flow_ratio", 0.0))
	if streak > 0 or tier > 0:
		var pw := 168.0
		var ph := 24.0
		var prect := Rect2(cx - pw * 0.5, py, pw, ph)
		var active_flow := tier >= 3
		var pulse := (0.85 + 0.15 * sin(_t * 6.0)) if (active_flow and not UiTokens.reduced_motion()) else 1.0
		var bg := Color(0.26, 0.18, 0.10, 0.90) if active_flow else Color(0.08, 0.11, 0.20, 0.76)
		var border := Color("ffe58f") if tier >= 4 else (Pal.AMBER if active_flow else Pal.with_alpha(Pal.AMBER, 0.48))
		UiDraw.round_rect(self, prect, 12, bg, Pal.with_alpha(border, pulse), 1.6 if active_flow else 1.2)
		var fill_w := maxf(0.0, (pw - 6.0) * clampf(ratio, 0.0, 1.0))
		if fill_w > 4.0:
			var fill_col := Color("ffd97d") if tier >= 4 else Pal.AMBER
			UiDraw.round_rect(self, Rect2(prect.position.x + 3.0, prect.position.y + 3.0, fill_w, ph - 6.0), 9, Pal.with_alpha(fill_col, 0.34 if active_flow else 0.24))
		var lbl := Loc.t("v2.flow.pill_radiant", [streak]) if tier >= 4 else (Loc.t("v2.flow.pill_active", [streak]) if active_flow else Loc.t("v2.flow.pill_build", [streak, RoofFlow.FLOW_THRESHOLD]))
		draw_string(_chip_font, Vector2(prect.position.x, py + 17.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, pw, 13, Color("fff3c4") if active_flow else Pal.CREAM)
