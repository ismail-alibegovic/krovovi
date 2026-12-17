class_name ChallengeScreen
extends ModalOverlay

signal play(mode: String, seed: int)
signal online_requested
var _which := "challenge"
var _tabs: Array[SoftButton] = []
var _challenge: VBoxContainer
var _statistics: VBoxContainer
var _achievement: VBoxContainer
var _intro: Label
var _daily: Label
var _weekly: Label
var _daily_button: SoftButton
var _weekly_button: SoftButton
var _friend: LineEdit
var _friend_button: SoftButton
var _back: SoftButton
var _online_btn: SoftButton
var _rows := {}
var _achievement_rows: Dictionary = {}
var _last_tick := -1


func _init() -> void:
	_fullscreen = true
	_max_width = 640
	_pad_x = 26


func _build_content() -> void:
	content.add_theme_constant_override("separation", 12)
	_back = add_header("back")
	_intro = add_section("")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 7)
	content.add_child(tabs)
	for id: String in ["challenge", "stats", "achievements"]:
		var tab := _tab_button()
		tab.pressed.connect(_set_tab.bind(id))
		tabs.add_child(tab)
		_tabs.append(tab)
	_challenge = VBoxContainer.new()
	_challenge.add_theme_constant_override("separation", 11)
	content.add_child(_challenge)
	var daily_card := _card(_challenge)
	_daily = _label(daily_card, 23, HORIZONTAL_ALIGNMENT_LEFT)
	_daily_button = _tab_button()
	_daily_button.kind = SoftButton.Kind.PRIMARY
	_daily_button.icon_name = "play"
	_daily_button.custom_minimum_size.y = 68
	_daily_button.pressed.connect(func(): _play("daily", -1))
	daily_card.add_child(_daily_button)
	var weekly_card := _card(_challenge)
	_weekly = _label(weekly_card, 23, HORIZONTAL_ALIGNMENT_LEFT)
	_weekly_button = _tab_button()
	_weekly_button.pressed.connect(func(): _play("weekly", -1))
	weekly_card.add_child(_weekly_button)
	var friend_card := _card(_challenge)
	var friend_row := HBoxContainer.new()
	friend_row.add_theme_constant_override("separation", 8)
	friend_card.add_child(friend_row)
	_friend = LineEdit.new()
	_friend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend.max_length = 15
	_friend.add_theme_font_override("font", Typo.ui_medium())
	_friend.add_theme_font_size_override("font_size", 24)
	_friend.custom_minimum_size.y = 58
	_friend.add_theme_color_override("font_color", UiDraw.PAPER_INK)
	_friend.add_theme_color_override("font_placeholder_color", Pal.with_alpha(UiDraw.PAPER_MUTED, 0.7))
	for state in ["normal", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = UiDraw.PAPER_CARD
		box.border_color = UiDraw.CLAY if state == "focus" else UiDraw.PAPER_LINE
		box.set_border_width_all(1 if state == "normal" else 2)
		box.set_corner_radius_all(18)
		box.content_margin_left = 18
		box.content_margin_right = 18
		_friend.add_theme_stylebox_override(state, box)
	_friend.text_changed.connect(func(_v): _refresh_friend())
	friend_row.add_child(_friend)
	_friend_button = _tab_button()
	_friend_button.size_flags_horizontal = Control.SIZE_FILL
	_friend_button.custom_minimum_size.x = 128
	_friend_button.pressed.connect(func(): _play("friend", ChallengeRules.decode_friend_code(_friend.text)))
	friend_row.add_child(_friend_button)

	_statistics = VBoxContainer.new()
	_statistics.add_theme_constant_override("separation", 8)
	content.add_child(_statistics)
	for id in ["runs", "roofs", "streak", "perfects", "mode_bests", "challenge_bests", "owned", "completed", "achievement_count"]:
		_rows[id] = _label(_statistics, 24)
	_achievement = VBoxContainer.new()
	content.add_child(_achievement)
	var scrolling := ScrollContainer.new()
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrolling.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_achievement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_achievement.add_child(scrolling)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrolling.add_child(list)
	for e: Array in AchievementBook.ENTRIES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		list.add_child(row)
		var badge := AchievementBadge.new()
		badge.glyph = e[4]
		row.add_child(badge)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 1)
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(stack)
		var title := _label(stack, 25, HORIZONTAL_ALIGNMENT_LEFT)
		var detail := _label(stack, 19, HORIZONTAL_ALIGNMENT_LEFT, UiDraw.PAPER_MUTED)
		_achievement_rows[e[0]] = [badge, title, detail]
	_online_btn = add_button("", SoftButton.Kind.SECONDARY, "online", 57, 22)
	action.connect(func(id):
		if id=="online":
			close_immediately()
			online_requested.emit()
		else:
			close()
	)


## An ink inset holding one challenge.
func _card(host: Control) -> VBoxContainer:
	var holder := SoftInset.new()
	holder.tint = UiDraw.PAPER_CARD
	host.add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 22
	box.offset_right = -22
	box.offset_top = 18
	box.offset_bottom = -18
	holder.add_child(box)
	box.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size.y = box.get_combined_minimum_size().y + 36.0)
	return box


func _tab_button() -> SoftButton:
	var b := SoftButton.new()
	b.paper = true
	b.font_size = 22
	b.kind = SoftButton.Kind.SECONDARY
	b.custom_minimum_size = Vector2(0, 61)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _label(host: Control, size_px: int, align := HORIZONTAL_ALIGNMENT_CENTER, color: Color = UiDraw.PAPER_INK) -> Label:
	var l := Typo.label("", Typo.ui_medium(), size_px, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_child(l)
	return l


func _play(mode: String, seed: int) -> void:
	if mode == "friend" and seed < 0:
		return
	close_immediately()
	play.emit(mode, seed)


func _refresh_friend() -> void:
	if is_instance_valid(_friend_button):
		_friend_button.disabled = ChallengeRules.decode_friend_code(_friend.text) < 0


func _set_tab(id: String) -> void:
	_which = id
	refresh_texts()


func show_panel() -> void:
	get_viewport().gui_release_focus()
	_which = "challenge"
	open()


func refresh_texts() -> void:
	if not is_instance_valid(_intro):
		return
	var ids := ["challenge", "stats", "achievements"]
	for i in ids.size():
		_tabs[i].text = Loc.t("challenge.tab." + ids[i])
		_tabs[i].kind = SoftButton.Kind.CHIP_ON if ids[i] == _which else SoftButton.Kind.CHIP
	_challenge.visible = _which == "challenge"
	_statistics.visible = _which == "stats"
	_achievement.visible = _which == "achievements"
	_intro.text = Loc.t("challenge.local").to_upper()
	_daily_button.text = Loc.t("challenge.play_daily")
	_friend.placeholder_text = "KRV1-00000000"
	_friend_button.text = Loc.t("challenge.join")
	_friend.tooltip_text = Loc.t("challenge.practice")
	set_header(Loc.t("challenge.menu"))
	_back.tooltip_text = Loc.t("collection.back")
	_online_btn.text = Loc.t("online.heading")
	_online_btn.visible = Online.enabled()
	_refresh_friend()
	_refresh_periods(int(Time.get_unix_time_from_system()))
	if _which == "stats":
		_refresh_stats()
	if _which == "achievements":
		_refresh_achievements()
	_queue_layout()


func _refresh_periods(now: int) -> void:
	var today := ChallengeRules.daily(now)
	var week := ChallengeRules.weekly(now)
	var local: Dictionary = Collection.ledger.state
	var d_best := int(local.daily.best) if today.id == int(local.daily.period) else 0
	var d_done: bool = today.id == int(local.daily.period) and bool(local.daily.awarded)
	var w_progress := int(local.weekly.progress) if week.id == int(local.weekly.period) else 0
	var w_done: bool = week.id == int(local.weekly.period) and bool(local.weekly.awarded)
	_daily.text = Loc.t("challenge.daily_status", [d_best, ChallengeRules.remaining(today.ends, now), Loc.t("challenge.earned") if d_done else Loc.t("challenge.goal_daily", [ChallengeRules.DAILY_ROOFS, ChallengeRules.DAILY_REWARD])])
	_weekly.text = Loc.t("challenge.weekly_status", [Loc.t("challenge.goal." + str(week.kind)), w_progress, week.target, ChallengeRules.remaining(week.ends, now), Loc.t("challenge.earned") if w_done else "+%d" % ChallengeRules.WEEKLY_REWARD])
	_weekly_button.visible = week.kind == "route"
	_weekly_button.text = Loc.t("challenge.play_weekly")


func _refresh_stats() -> void:
	var local: Dictionary = Collection.ledger.state
	for id in ["runs", "roofs", "streak", "perfects"]:
		_rows[id].text = Loc.t("challenge.stat." + id, [int(local.stats[id])])
	_rows.mode_bests.text = Loc.t("challenge.stat.mode_bests", [Save.best_score(), Save.best_score("bonus"), Save.best_score("endless")])
	_rows.challenge_bests.text = Loc.t("challenge.stat.challenge_bests", [int(local.stats.daily_best), int(local.stats.weekly_best)])
	_rows.owned.text = Loc.t("challenge.stat.owned", [local.owned.city.size(), local.owned.cat.size()])
	_rows.completed.text = Loc.t("challenge.stat.completed", [int(local.stats.dailies), int(local.stats.weeklies)])
	_rows.achievement_count.text = Loc.t("challenge.stat.achievement_count", [local.achievements.size(), AchievementBook.ENTRIES.size()])


func _refresh_achievements() -> void:
	var local: Dictionary = Collection.ledger.state
	for e: Array in AchievementBook.ENTRIES:
		var row: Array = _achievement_rows[e[0]]
		var progress := mini(AchievementBook.value(e[1], local), int(e[2]))
		row[0].done = local.achievements.has(e[0])
		row[0].queue_redraw()
		row[1].text = Loc.t("achievement." + str(e[0]) + ".name") + "  %d/%d" % [progress, e[2]]
		row[2].text = Loc.t("achievement." + str(e[0]) + ".desc") + ("  ·  +%d" % e[3] if e[3] else "")


func _process(delta: float) -> void:
	super._process(delta)
	if is_open() and _which == "challenge":
		var now := int(Time.get_unix_time_from_system())
		if now != _last_tick:
			_last_tick = now
			_refresh_periods(now)


class AchievementBadge:
	extends Control
	var glyph: int
	var done := false

	func _ready() -> void:
		custom_minimum_size = Vector2(58, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := Vector2(29, 28)
		var ink := UiDraw.CLAY if done else UiDraw.PAPER_MUTED
		draw_circle(center, 24, Pal.with_alpha(ink, 0.15), true, -1.0, true)
		draw_arc(center, 23, -PI, PI, 24, Pal.with_alpha(ink, 0.65), 1.4, true)
		match glyph:
			2, 8, 9:
				draw_arc(center, 10, 0.28, 5.2, 20, ink, 2.3, true)
				UiDraw.sparkle(self, center + Vector2(8, -6), 5.0 + (glyph % 3) * 2, ink)
			3, 6, 14:
				draw_circle(center + Vector2(0, 5), 5 + glyph % 3, ink)
				for i in range(-1, 2):
					draw_circle(center + Vector2(i * 7, -4 - abs(i) * -2), 2.8, ink)
			5, 7, 10:
				draw_arc(center, 11, 0, TAU, 20, ink, 1.7, true)
				draw_line(center - Vector2(10, 0), center + Vector2(10, 0), ink, 1.6, true)
				draw_arc(center, 6 + glyph % 4, -PI / 2, PI / 2, 14, ink, 1.6, true)
			4, 11, 13:
				UiDraw.sparkle(self, center, 12.0, ink)
				draw_circle(center + Vector2(8, -8), 1 + glyph % 3, ink)
			15:
				draw_polyline(PackedVector2Array([center + Vector2(-11,-7), center + Vector2(10,-7), center + Vector2(5,0), center + Vector2(7,10), center + Vector2(-2,10), center + Vector2(-4,0)]), ink, 2.2, true)
			_:
				var rise := 5 + glyph % 7
				draw_polyline(PackedVector2Array([center + Vector2(-13,3), center + Vector2(0,-rise), center + Vector2(12,3), center + Vector2(8,3),center + Vector2(8,10), center + Vector2(-8,10), center + Vector2(-8,3)]), ink, 2.2, true)
