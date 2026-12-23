class_name ChallengeScreen
extends FullScreenPage
## Dedicated full-screen hub for Daily/Weekly Challenges, Rooftop Statistics
## dashboard, and Milestone achievements — unified under the KROVOVI twilight
## editorial design system.

signal play(mode: String, seed: int)
signal online_requested

var _which := "challenge"
var _back: SoftButton
var _heading: Label
var _sub_badge: Label
var _tabs: Array[SoftButton] = []

var _scroll: ScrollContainer
var _challenge_box: VBoxContainer
var _stats_box: VBoxContainer
var _milestones_box: VBoxContainer

# Challenges tab cards & controls
var _daily_card: ChallengeCard
var _daily_button: SoftButton
var _weekly_card: ChallengeCard
var _weekly_button: SoftButton
var _friend_card: FriendPracticeCard
var _friend: LineEdit
var _friend_button: SoftButton
var _online_btn: SoftButton

# Statistics tab visual dashboard + hidden contract labels (_rows)
var _kpi_grid: GridContainer
var _kpi_tiles: Dictionary = {}
var _precision_card: PrecisionCard
var _modes_card: ModesBestCard
var _summary_row: HBoxContainer
var _challenge_summary: SummaryCard
var _collection_summary: SummaryCard
var _rows := {}

# Milestones tab header + styled achievement cards
var _milestone_header: MilestoneHeaderCard
var _milestone_list: VBoxContainer
var _achievement_rows: Dictionary = {}
var _last_tick := -1


func _build() -> void:
	# --- Top header --------------------------------------------------------
	_back = SoftButton.new()
	_back.name = "Back"
	_back.kind = SoftButton.Kind.ICON
	_back.icon_name = "back"
	_back.custom_minimum_size = Vector2(58, 58)
	_back.pressed.connect(close)
	add_child(_back)

	_heading = Typo.label("", Typo.heading(), 34, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_heading)

	_sub_badge = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 1.8), 13, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.88), HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_sub_badge)

	# --- Segmented 3-tab bar -----------------------------------------------
	for id: String in ["challenge", "stats", "achievements"]:
		var tab := SoftButton.new()
		tab.name = "Tab_" + id
		tab.custom_minimum_size = Vector2(0, 46)
		tab.kind = SoftButton.Kind.SUBTLE
		tab.font_size = 18
		tab.corner_radius_override = 18
		tab.pressed.connect(_set_tab.bind(id))
		add_child(tab)
		_tabs.append(tab)

	# --- Scrollable body ---------------------------------------------------
	_scroll = ScrollContainer.new()
	_scroll.name = "ChallengeScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_scroll)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	_scroll.add_child(body)

	_build_challenges_tab(body)
	_build_stats_tab(body)
	_build_milestones_tab(body)

	Loc.language_changed.connect(func(_l: String) -> void:
		if _heading != null:
			refresh_texts()
	)


func _build_challenges_tab(parent: Control) -> void:
	_challenge_box = VBoxContainer.new()
	_challenge_box.name = "ChallengesTab"
	_challenge_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_challenge_box.add_theme_constant_override("separation", 16)
	parent.add_child(_challenge_box)

	# 1. Daily challenge hero card
	_daily_card = ChallengeCard.new()
	_daily_card.accent = UiTokens.ACCENT_SUNSET
	_daily_card.icon_kind = "sun"
	_daily_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_challenge_box.add_child(_daily_card)

	_daily_button = SoftButton.new()
	_daily_button.name = "PlayDaily"
	_daily_button.kind = SoftButton.Kind.PRIMARY
	_daily_button.lead_icon = "play"
	_daily_button.font_size = 22
	_daily_button.corner_radius_override = 18
	_daily_button.sound = "ui_confirm"
	_daily_button.custom_minimum_size = Vector2(0, 58)
	_daily_button.pressed.connect(func() -> void: _play("daily", -1))
	_daily_card.cta_holder.add_child(_daily_button)

	# 2. Weekly goal card
	_weekly_card = ChallengeCard.new()
	_weekly_card.accent = Color("8BA4E6")
	_weekly_card.icon_kind = "star"
	_weekly_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_challenge_box.add_child(_weekly_card)

	_weekly_button = SoftButton.new()
	_weekly_button.name = "PlayWeekly"
	_weekly_button.kind = SoftButton.Kind.SECONDARY
	_weekly_button.lead_icon = "play"
	_weekly_button.font_size = 20
	_weekly_button.corner_radius_override = 18
	_weekly_button.custom_minimum_size = Vector2(0, 54)
	_weekly_button.pressed.connect(func() -> void: _play("weekly", -1))
	_weekly_card.cta_holder.add_child(_weekly_button)

	# 3. Friend code practice card
	_friend_card = FriendPracticeCard.new()
	_friend_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_challenge_box.add_child(_friend_card)

	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	_friend_card.row_holder.add_child(f_row)

	_friend = Typo.field(LineEdit.new(), 20)
	_friend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend.custom_minimum_size = Vector2(0, 54)
	_friend.max_length = 15
	_friend.text_changed.connect(func(_v: String) -> void: _refresh_friend())
	f_row.add_child(_friend)

	_friend_button = SoftButton.new()
	_friend_button.name = "FriendPractice"
	_friend_button.kind = SoftButton.Kind.SECONDARY
	_friend_button.font_size = 18
	_friend_button.corner_radius_override = 16
	_friend_button.custom_minimum_size = Vector2(130, 54)
	_friend_button.pressed.connect(func() -> void: _play("friend", ChallengeRules.decode_friend_code(_friend.text)))
	f_row.add_child(_friend_button)

	_online_btn = SoftButton.new()
	_online_btn.name = "OnlineButton"
	_online_btn.kind = SoftButton.Kind.SECONDARY
	_online_btn.font_size = 20
	_online_btn.corner_radius_override = 18
	_online_btn.custom_minimum_size = Vector2(0, 56)
	_online_btn.pressed.connect(func() -> void:
		close_immediately()
		online_requested.emit()
	)
	_challenge_box.add_child(_online_btn)


func _build_stats_tab(parent: Control) -> void:
	_stats_box = VBoxContainer.new()
	_stats_box.name = "StatsTab"
	_stats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_box.add_theme_constant_override("separation", 14)
	parent.add_child(_stats_box)

	# 2x2 Hero KPI grid
	_kpi_grid = GridContainer.new()
	_kpi_grid.columns = 2
	_kpi_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kpi_grid.add_theme_constant_override("h_separation", 12)
	_kpi_grid.add_theme_constant_override("v_separation", 12)
	_stats_box.add_child(_kpi_grid)

	var kpi_specs := [
		["runs", "play", Color("8BA4E6")],
		["roofs", "roof", UiTokens.ACCENT_TERRACOTTA],
		["perfects", "sparkle", UiTokens.ACCENT_SUNSET],
		["streak", "crown", UiTokens.STATE_SUCCESS],
	]
	for spec in kpi_specs:
		var tile := StatKpiTile.new()
		tile.icon_kind = str(spec[1])
		tile.accent = spec[2]
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0, 122)
		_kpi_grid.add_child(tile)
		_kpi_tiles[str(spec[0])] = tile

	# Precision accuracy bar card
	_precision_card = PrecisionCard.new()
	_precision_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_precision_card.custom_minimum_size = Vector2(0, 96)
	_stats_box.add_child(_precision_card)

	# Mode high-scores 3-column card (Classic / Bonus / Endless)
	_modes_card = ModesBestCard.new()
	_modes_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modes_card.custom_minimum_size = Vector2(0, 128)
	_stats_box.add_child(_modes_card)

	# Bottom 2-column summary row (Challenges & Wardrobe/Milestones)
	_summary_row = HBoxContainer.new()
	_summary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_row.add_theme_constant_override("separation", 12)
	_stats_box.add_child(_summary_row)

	_challenge_summary = SummaryCard.new()
	_challenge_summary.accent = UiTokens.ACCENT_SUNSET
	_challenge_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_challenge_summary.custom_minimum_size = Vector2(0, 134)
	_summary_row.add_child(_challenge_summary)

	_collection_summary = SummaryCard.new()
	_collection_summary.accent = UiTokens.STATE_SUCCESS
	_collection_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_summary.custom_minimum_size = Vector2(0, 134)
	_summary_row.add_child(_collection_summary)

	# Keep hidden contract labels synced for automated smoke assertions.
	var contract_holder := Control.new()
	contract_holder.visible = false
	_stats_box.add_child(contract_holder)
	for id in ["runs", "roofs", "streak", "perfects", "mode_bests", "challenge_bests", "owned", "completed", "achievement_count"]:
		var lbl := Label.new()
		contract_holder.add_child(lbl)
		_rows[id] = lbl


func _build_milestones_tab(parent: Control) -> void:
	_milestones_box = VBoxContainer.new()
	_milestones_box.name = "MilestonesTab"
	_milestones_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_milestones_box.add_theme_constant_override("separation", 12)
	parent.add_child(_milestones_box)

	_milestone_header = MilestoneHeaderCard.new()
	_milestone_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_milestone_header.custom_minimum_size = Vector2(0, 104)
	_milestones_box.add_child(_milestone_header)

	_milestone_list = VBoxContainer.new()
	_milestone_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_milestone_list.add_theme_constant_override("separation", 10)
	_milestones_box.add_child(_milestone_list)

	for e: Array in AchievementBook.ENTRIES:
		var card := MilestoneCard.new()
		card.glyph = int(e[4])
		card.reward_coins = int(e[3])
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 96)
		_milestone_list.add_child(card)
		_achievement_rows[e[0]] = card


func _draw() -> void:
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([UiTokens.SURFACE_TWILIGHT.darkened(0.22), UiTokens.SURFACE_TWILIGHT.darkened(0.22), UiTokens.BG_MIDNIGHT, UiTokens.BG_MIDNIGHT]))
	# Subtle warm twilight glow behind header
	UiTokens.draw_radial_fan(self, Vector2(size.x * 0.82, 92.0), size.x * 0.50, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.08), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), 1e9, 28)


func _layout() -> void:
	if _heading == null or size.x < 10.0:
		return
	var w := size.x
	var h := size.y
	var pad := clampf(w * 0.045, 18.0, 44.0)
	var cw := minf(w - pad * 2.0, 640.0)
	var left := (w - cw) * 0.5
	var top := maxf(20.0, safe_top - 8.0)
	var bottom_pad := maxf(18.0, safe_bottom - 4.0)

	_back.position = Vector2(left - 4.0, top)
	_back.size = Vector2(58, 58)
	_heading.position = Vector2(left + 64.0, top - 2.0)
	_heading.size = Vector2(cw - 68.0, 40)
	_sub_badge.position = Vector2(left + 66.0, top + 38.0)
	_sub_badge.size = Vector2(cw - 68.0, 20)

	# 3-tab segmented switcher
	var tabs_y := top + 68.0
	var tab_gap := 8.0
	var tab_w := (cw - tab_gap * 2.0) / 3.0
	var tab_fs := 15 if tab_w < 135.0 else 18
	for i in _tabs.size():
		_tabs[i].font_size = tab_fs
		_tabs[i].position = Vector2(left + float(i) * (tab_w + tab_gap), tabs_y)
		_tabs[i].size = Vector2(tab_w, 46)

	var scroll_y := tabs_y + 60.0
	_scroll.position = Vector2(left, scroll_y)
	_scroll.size = Vector2(cw, maxf(180.0, h - scroll_y - bottom_pad))
	if _summary_row != null:
		_summary_row.add_theme_constant_override("separation", 10 if cw < 420.0 else 12)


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
	if _scroll != null:
		_scroll.scroll_vertical = 0
	refresh_texts()


func show_panel() -> void:
	get_viewport().gui_release_focus()
	_which = "challenge"
	if _scroll != null:
		_scroll.scroll_vertical = 0
	open()


func refresh_texts() -> void:
	if not is_instance_valid(_heading):
		return
	var ids := ["challenge", "stats", "achievements"]
	for i in ids.size():
		_tabs[i].text = Loc.t("challenge.tab." + ids[i])
		_tabs[i].kind = SoftButton.Kind.ON if ids[i] == _which else SoftButton.Kind.SUBTLE
		_tabs[i].queue_redraw()
	_heading.text = Loc.t("challenge.tab." + _which)
	_sub_badge.text = Loc.t("challenge.local")
	_back.tooltip_text = Loc.t("collection.back")

	_challenge_box.visible = _which == "challenge"
	_stats_box.visible = _which == "stats"
	_milestones_box.visible = _which == "achievements"

	_daily_button.text = Loc.t("challenge.play_daily")
	_friend.placeholder_text = "KRV1-00000000"
	_friend_button.text = Loc.t("challenge.join")
	_friend.tooltip_text = Loc.t("challenge.practice")
	_friend_card.kicker = Loc.t("challenge.join").to_upper()
	_friend_card.hint = Loc.t("challenge.practice")
	_friend_card.queue_redraw()
	_online_btn.text = Loc.t("online.heading")
	_online_btn.visible = Online.enabled()

	_refresh_friend()
	_refresh_periods(int(Time.get_unix_time_from_system()))
	_refresh_stats()
	_refresh_achievements()
	_layout()


func _refresh_periods(now: int) -> void:
	var today := ChallengeRules.daily(now)
	var week := ChallengeRules.weekly(now)
	var local: Dictionary = Collection.ledger.state
	var d_best := int(local.daily.best) if today.id == int(local.daily.period) else 0
	var d_done: bool = today.id == int(local.daily.period) and bool(local.daily.awarded)
	var w_progress := int(local.weekly.progress) if week.id == int(local.weekly.period) else 0
	var w_done: bool = week.id == int(local.weekly.period) and bool(local.weekly.awarded)

	_daily_card.kicker = Loc.t("online.daily").to_upper()
	_daily_card.timer_text = ChallengeRules.remaining(today.ends, now)
	_daily_card.headline = Loc.t("challenge.goal_daily", [ChallengeRules.DAILY_ROOFS, ChallengeRules.DAILY_REWARD])
	_daily_card.progress_value = mini(d_best, ChallengeRules.DAILY_ROOFS)
	_daily_card.progress_max = ChallengeRules.DAILY_ROOFS
	_daily_card.progress_caption = "%s %d / %d" % [Loc.t("menu.best"), d_best, ChallengeRules.DAILY_ROOFS]
	_daily_card.reward_text = Loc.t("challenge.earned") if d_done else "+%d" % ChallengeRules.DAILY_REWARD
	_daily_card.done = d_done
	_daily_card.queue_redraw()

	_weekly_card.kicker = Loc.t("online.weekly").to_upper()
	_weekly_card.timer_text = ChallengeRules.remaining(week.ends, now)
	_weekly_card.headline = Loc.t("challenge.goal." + str(week.kind))
	_weekly_card.progress_value = mini(w_progress, int(week.target))
	_weekly_card.progress_max = maxi(1, int(week.target))
	_weekly_card.progress_caption = "%d / %d" % [w_progress, int(week.target)]
	_weekly_card.reward_text = Loc.t("challenge.earned") if w_done else "+%d" % ChallengeRules.WEEKLY_REWARD
	_weekly_card.done = w_done
	_weekly_card.queue_redraw()

	_weekly_button.visible = week.kind == "route"
	_weekly_button.text = Loc.t("challenge.play_weekly")
	_weekly_card.sync_min_height()
	_daily_card.sync_min_height()


func _refresh_stats() -> void:
	var local: Dictionary = Collection.ledger.state
	var runs := int(local.stats.runs)
	var roofs := int(local.stats.roofs)
	var streak := int(local.stats.streak)
	var perfects := int(local.stats.perfects)

	# Keep contract labels synced
	for id in ["runs", "roofs", "streak", "perfects"]:
		_rows[id].text = Loc.t("challenge.stat." + id, [int(local.stats[id])])
	_rows.mode_bests.text = Loc.t("challenge.stat.mode_bests", [Save.best_score(), Save.best_score("bonus"), Save.best_score("endless")])
	_rows.challenge_bests.text = Loc.t("challenge.stat.challenge_bests", [int(local.stats.daily_best), int(local.stats.weekly_best)])
	_rows.owned.text = Loc.t("challenge.stat.owned", [local.owned.city.size(), local.owned.cat.size()])
	_rows.completed.text = Loc.t("challenge.stat.completed", [int(local.stats.dailies), int(local.stats.weeklies)])
	_rows.achievement_count.text = Loc.t("challenge.stat.achievement_count", [local.achievements.size(), AchievementBook.ENTRIES.size()])

	# Extract clean labels (strip ": %d" suffix from localized stat strings)
	_set_kpi("runs", _strip_stat_label(Loc.t("challenge.stat.runs", [0])), str(runs))
	_set_kpi("roofs", _strip_stat_label(Loc.t("challenge.stat.roofs", [0])), str(roofs))
	_set_kpi("perfects", _strip_stat_label(Loc.t("challenge.stat.perfects", [0])), str(perfects))
	_set_kpi("streak", _strip_stat_label(Loc.t("challenge.stat.streak", [0])), str(streak))

	var pct := (float(perfects) / float(maxi(1, roofs))) if roofs > 0 else 0.0
	_precision_card.title = _strip_stat_label(Loc.t("challenge.stat.perfects", [0]))
	_precision_card.ratio = clampf(pct, 0.0, 1.0)
	_precision_card.detail = "%d / %d  (%d%%)" % [perfects, roofs, int(round(pct * 100.0))]
	_precision_card.queue_redraw()

	_modes_card.heading = Loc.t("menu.best").to_upper()
	_modes_card.labels = [Loc.t("menu.classic"), Loc.t("menu.bonus"), Loc.t("menu.endless")]
	_modes_card.values = [Save.best_score(), Save.best_score("bonus"), Save.best_score("endless")]
	_modes_card.queue_redraw()

	_challenge_summary.heading = Loc.t("challenge.tab.challenge").to_upper()
	_challenge_summary.lines = [
		[Loc.t("online.daily"), str(int(local.stats.daily_best))],
		[Loc.t("online.weekly"), str(int(local.stats.weekly_best))],
		[Loc.t("challenge.earned"), "%d / %d" % [int(local.stats.dailies), int(local.stats.weeklies)]],
	]
	_challenge_summary.queue_redraw()

	_collection_summary.heading = Loc.t("collection.heading").to_upper()
	_collection_summary.lines = [
		[Loc.t("collection.tab.city"), "%d / %d" % [local.owned.city.size(), CollectionCatalog.CITIES.size()]],
		[Loc.t("collection.tab.cat"), "%d / %d" % [local.owned.cat.size(), CollectionCatalog.CATS.size()]],
		[Loc.t("challenge.tab.achievements"), "%d / %d" % [local.achievements.size(), AchievementBook.ENTRIES.size()]],
	]
	_collection_summary.queue_redraw()


func _set_kpi(id: String, label: String, val: String) -> void:
	var tile: StatKpiTile = _kpi_tiles.get(id)
	if tile != null:
		tile.label_text = label
		tile.value_text = val
		tile.queue_redraw()


static func _strip_stat_label(raw: String) -> String:
	var idx := raw.find(":")
	if idx > 0:
		return raw.substr(0, idx).strip_edges()
	return raw


func _refresh_achievements() -> void:
	var local: Dictionary = Collection.ledger.state
	var done_count := 0
	for e: Array in AchievementBook.ENTRIES:
		var card: MilestoneCard = _achievement_rows[e[0]]
		var target := maxi(1, int(e[2]))
		var progress := mini(AchievementBook.value(e[1], local), target)
		var is_done: bool = local.achievements.has(e[0])
		if is_done:
			done_count += 1
		card.done = is_done
		card.title_text = Loc.t("achievement." + str(e[0]) + ".name")
		card.desc_text = Loc.t("achievement." + str(e[0]) + ".desc")
		card.progress_val = progress
		card.progress_max = target
		card.queue_redraw()
	_milestone_header.title_text = Loc.t("challenge.tab.achievements")
	_milestone_header.done_count = done_count
	_milestone_header.total_count = AchievementBook.ENTRIES.size()
	_milestone_header.queue_redraw()


func _animate(_delta: float) -> void:
	if is_open() and _which == "challenge":
		var now := int(Time.get_unix_time_from_system())
		if now != _last_tick:
			_last_tick = now
			_refresh_periods(now)


# ---------------------------------------------------------------------------
# Custom visual cards
# ---------------------------------------------------------------------------
class ChallengeCard:
	extends Control
	var accent := UiTokens.ACCENT_SUNSET
	var icon_kind := "sun"
	var kicker := ""
	var timer_text := ""
	var headline := ""
	var progress_value := 0
	var progress_max := 12
	var progress_caption := ""
	var reward_text := ""
	var done := false
	var cta_holder: VBoxContainer

	func _init() -> void:
		cta_holder = VBoxContainer.new()
		cta_holder.add_theme_constant_override("separation", 8)
		add_child(cta_holder)

	func sync_min_height() -> void:
		var has_cta := false
		for c in cta_holder.get_children():
			if c is Control and (c as Control).visible:
				has_cta = true
		var cta_h := cta_holder.get_combined_minimum_size().y if has_cta else 0.0
		custom_minimum_size.y = 148.0 + (cta_h + 16.0 if has_cta else 0.0)
		_position_cta()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_position_cta()

	func _position_cta() -> void:
		if cta_holder == null:
			return
		cta_holder.position = Vector2(20.0, 146.0)
		cta_holder.size = Vector2(maxf(40.0, size.x - 40.0), maxf(0.0, size.y - 164.0))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var fill := Pal.mix(UiTokens.SURFACE_TWILIGHT, UiTokens.BG_MIDNIGHT, 0.25)
		var border := Pal.with_alpha(UiTokens.STATE_SUCCESS if done else accent, 0.45)
		UiDraw.round_rect(self, r, 22, Pal.with_alpha(fill, 0.94), border, 1)
		# Soft top atmospheric glow tucked neatly inside the rounded card
		UiTokens.draw_radial_fan(self, Vector2(68.0, 56.0), 54.0, Pal.with_alpha(UiTokens.STATE_SUCCESS if done else accent, 0.16), Pal.with_alpha(accent, 0.0), r.end.y, 24)
		draw_line(Vector2(22.0, 1.5), Vector2(size.x - 22.0, 1.5), Pal.with_alpha(UiTokens.STATE_SUCCESS if done else accent, 0.48), 2.0, true)

		# Medallion icon
		var ic := Vector2(44.0, 44.0)
		var icol := UiTokens.STATE_SUCCESS if done else accent
		draw_circle(ic, 20.0, Pal.with_alpha(icol, 0.16))
		draw_arc(ic, 19.5, 0.0, TAU, 28, Pal.with_alpha(icol, 0.55), 1.5, true)
		if icon_kind == "sun":
			draw_circle(ic, 6.5, icol)
			for k in 8:
				var a := TAU * float(k) / 8.0
				draw_line(ic + Vector2.from_angle(a) * 9.5, ic + Vector2.from_angle(a) * 13.0, icol, 2.0, true)
		else:
			UiDraw.star(self, ic, 10.5, icol)

		# Kicker + countdown pill on top row
		var f_k := Typo.with_spacing(Typo.ui_semibold(), 2.0)
		draw_string(f_k, Vector2(76.0, 36.0), kicker, HORIZONTAL_ALIGNMENT_LEFT, size.x - 210.0, 14, icol)

		var f_t := Typo.ui_medium()
		var t_w := f_t.get_string_size(timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0
		var tr := Rect2(size.x - 20.0 - t_w, 20.0, t_w, 26.0)
		UiDraw.round_rect(self, tr, 13, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.65), UiTokens.BORDER_SUBTLE, 1)
		draw_string(f_t, Vector2(tr.position.x, tr.position.y + Typo.baseline(f_t, 13, 26.0)), timer_text, HORIZONTAL_ALIGNMENT_CENTER, t_w, 13, UiTokens.INK_SECONDARY)

		# Headline
		var f_h := Typo.heading_soft()
		var fs_h := 22 if size.x >= 440.0 else 19
		draw_string(f_h, Vector2(76.0, 64.0), headline, HORIZONTAL_ALIGNMENT_LEFT, size.x - 96.0, fs_h, UiTokens.INK_IVORY)

		# Progress bar + reward pill row
		var bar_y := 96.0
		var f_r := Typo.ui_semibold()
		var rw := f_r.get_string_size(reward_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.0
		var r_rect := Rect2(size.x - 20.0 - rw, bar_y - 4.0, rw, 30.0)
		var r_col := UiTokens.STATE_SUCCESS if done else UiTokens.ACCENT_SUNSET
		UiDraw.round_rect(self, r_rect, 15, Pal.with_alpha(r_col, 0.16), Pal.with_alpha(r_col, 0.48), 1)
		draw_string(f_r, Vector2(r_rect.position.x, r_rect.position.y + Typo.baseline(f_r, 14, 30.0)), reward_text, HORIZONTAL_ALIGNMENT_CENTER, rw, 14, r_col)

		var bar_w := maxf(80.0, r_rect.position.x - 36.0)
		var bar_rect := Rect2(20.0, bar_y + 12.0, bar_w, 10.0)
		UiDraw.round_rect(self, bar_rect, 5, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72))
		var frac := clampf(float(progress_value) / float(maxi(1, progress_max)), 0.0, 1.0)
		if frac > 0.001:
			var fill_w := maxf(10.0, bar_w * frac)
			UiDraw.round_rect(self, Rect2(bar_rect.position, Vector2(fill_w, 10.0)), 5, UiTokens.STATE_SUCCESS if done else accent)
		draw_string(Typo.ui_medium(), Vector2(20.0, bar_y + 4.0), progress_caption, HORIZONTAL_ALIGNMENT_LEFT, bar_w, 14, UiTokens.INK_SECONDARY)


class FriendPracticeCard:
	extends Control
	var kicker := ""
	var hint := ""
	var row_holder: VBoxContainer

	func _init() -> void:
		custom_minimum_size = Vector2(0, 142)
		row_holder = VBoxContainer.new()
		add_child(row_holder)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and row_holder != null:
			row_holder.position = Vector2(18.0, 74.0)
			row_holder.size = Vector2(maxf(40.0, size.x - 36.0), 56.0)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.72), UiTokens.BORDER_SUBTLE, 1)
		var f_k := Typo.with_spacing(Typo.ui_semibold(), 2.0)
		draw_string(f_k, Vector2(20.0, 32.0), kicker, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40.0, 13, UiTokens.ACCENT_SUNSET)
		draw_string(Typo.ui_regular(), Vector2(20.0, 56.0), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40.0, 14, UiTokens.INK_SECONDARY)


class StatKpiTile:
	extends Control
	var icon_kind := "play"
	var accent := UiTokens.ACCENT_SUNSET
	var label_text := ""
	var value_text := "0"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.90), UiTokens.BORDER_SUBTLE, 1)
		draw_line(Vector2(22.0, 1.5), Vector2(size.x - 22.0, 1.5), Pal.with_alpha(accent, 0.55), 2.0, true)
		UiTokens.draw_radial_fan(self, Vector2(size.x - 32.0, 32.0), 28.0, Pal.with_alpha(accent, 0.16), Pal.with_alpha(accent, 0.0), r.end.y, 20)

		# Small icon badge top-right
		var ic := Vector2(size.x - 28.0, 28.0)
		draw_circle(ic, 14.0, Pal.with_alpha(accent, 0.16))
		match icon_kind:
			"play":
				draw_colored_polygon(PackedVector2Array([ic + Vector2(-4, -6), ic + Vector2(6, 0), ic + Vector2(-4, 6)]), accent)
			"roof":
				draw_polyline(PackedVector2Array([ic + Vector2(-8, 2), ic + Vector2(0, -6), ic + Vector2(8, 2)]), accent, 2.2, true)
				draw_rect(Rect2(ic.x - 5.0, ic.y + 1.0, 10.0, 6.0), Pal.with_alpha(accent, 0.72))
			"sparkle":
				UiDraw.sparkle(self, ic, 8.5, accent)
			"crown":
				draw_colored_polygon(PackedVector2Array([
					ic + Vector2(-7, 5), ic + Vector2(-8, -4), ic + Vector2(-3, 0),
					ic + Vector2(0, -6), ic + Vector2(3, 0), ic + Vector2(8, -4), ic + Vector2(7, 5)
				]), accent)

		# Big crisp numeral + clean caption
		var f_v := Typo.display(700.0, 60.0, 30.0, 0.0)
		draw_string(f_v, Vector2(18.0, 68.0), value_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 58.0, 42, UiTokens.INK_IVORY)
		draw_string(Typo.ui_medium(), Vector2(18.0, size.y - 18.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32.0, 14, UiTokens.INK_SECONDARY)


class PrecisionCard:
	extends Control
	var title := ""
	var detail := ""
	var ratio := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.90), UiTokens.BORDER_SUBTLE, 1)
		draw_string(Typo.ui_semibold(), Vector2(20.0, 36.0), title, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.55, 16, UiTokens.INK_IVORY)
		draw_string(Typo.ui_semibold(), Vector2(size.x * 0.45, 36.0), detail, HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.55 - 20.0, 15, UiTokens.ACCENT_SUNSET)
		var bar := Rect2(20.0, 56.0, size.x - 40.0, 14.0)
		UiDraw.round_rect(self, bar, 7, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.78))
		if ratio > 0.005:
			var fw := maxf(14.0, bar.size.x * ratio)
			UiDraw.round_rect(self, Rect2(bar.position, Vector2(fw, 14.0)), 7, UiTokens.ACCENT_SUNSET)
			draw_line(Vector2(bar.position.x + 8.0, bar.position.y + 3.0), Vector2(bar.position.x + fw - 8.0, bar.position.y + 3.0), Pal.with_alpha(UiTokens.INK_IVORY, 0.42), 1.6, true)


class ModesBestCard:
	extends Control
	var heading := ""
	var labels: Array[String] = []
	var values: Array[int] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.90), UiTokens.BORDER_SUBTLE, 1)
		draw_string(Typo.with_spacing(Typo.ui_semibold(), 2.0), Vector2(20.0, 30.0), heading, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40.0, 13, UiTokens.INK_MUTED)
		var n := mini(labels.size(), values.size())
		if n == 0:
			return
		var col_w := (size.x - 32.0) / float(n)
		var f_v := Typo.display(700.0, 50.0, 20.0, 0.0)
		for i in n:
			var bx := 16.0 + float(i) * col_w
			var cell := Rect2(bx + 4.0, 42.0, col_w - 8.0, size.y - 56.0)
			var is_endless := i == 2
			UiDraw.round_rect(self, cell, 14, Pal.with_alpha(UiTokens.ACCENT_SUNSET if is_endless else UiTokens.SURFACE_DEEP, 0.14 if is_endless else 0.45), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.36) if is_endless else UiTokens.BORDER_SUBTLE, 1)
			draw_string(f_v, Vector2(cell.position.x, cell.position.y + 42.0), str(values[i]), HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, 30, UiTokens.ACCENT_SUNSET if is_endless else UiTokens.INK_IVORY)
			draw_string(Typo.ui_medium(), Vector2(cell.position.x, cell.end.y - 10.0), labels[i], HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, 13, UiTokens.INK_SECONDARY)


class SummaryCard:
	extends Control
	var heading := ""
	var accent := UiTokens.ACCENT_SUNSET
	var lines: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.88), UiTokens.BORDER_SUBTLE, 1)
		draw_string(Typo.with_spacing(Typo.ui_semibold(), 1.8), Vector2(16.0, 30.0), heading, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32.0, 12, accent)
		var y := 58.0
		for pair in lines:
			draw_string(Typo.ui_regular(), Vector2(16.0, y), str(pair[0]), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.62, 14, UiTokens.INK_SECONDARY)
			draw_string(Typo.ui_semibold(), Vector2(size.x * 0.45, y), str(pair[1]), HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.55 - 16.0, 15, UiTokens.INK_IVORY)
			y += 28.0


class MilestoneHeaderCard:
	extends Control
	var title_text := ""
	var done_count := 0
	var total_count := 16

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.SURFACE_ELEVATED, 0.92), UiTokens.BORDER_ACCENT, 1)
		UiTokens.draw_radial_fan(self, Vector2(size.x * 0.86, 46.0), 96.0, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.16), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), r.end.y, 24)
		var ratio := clampf(float(done_count) / float(maxi(1, total_count)), 0.0, 1.0)
		var pct := int(round(ratio * 100.0))
		draw_string(Typo.heading_soft(), Vector2(20.0, 38.0), "%d / %d" % [done_count, total_count], HORIZONTAL_ALIGNMENT_LEFT, 160.0, 28, UiTokens.ACCENT_SUNSET)
		draw_string(Typo.ui_medium(), Vector2(132.0, 36.0), title_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 210.0, 16, UiTokens.INK_SECONDARY)
		draw_string(Typo.ui_semibold(), Vector2(size.x - 84.0, 36.0), "%d%%" % pct, HORIZONTAL_ALIGNMENT_RIGHT, 64.0, 18, UiTokens.INK_IVORY)
		var bar := Rect2(20.0, 62.0, size.x - 40.0, 14.0)
		UiDraw.round_rect(self, bar, 7, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.78))
		if ratio > 0.005:
			UiDraw.round_rect(self, Rect2(bar.position, Vector2(maxf(14.0, bar.size.x * ratio), 14.0)), 7, UiTokens.STATE_SUCCESS if done_count >= total_count else UiTokens.ACCENT_SUNSET)


class MilestoneCard:
	extends Control
	var glyph := 0
	var done := false
	var reward_coins := 0
	var title_text := ""
	var desc_text := ""
	var progress_val := 0
	var progress_max := 1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := Pal.mix(UiTokens.SURFACE_TWILIGHT, UiTokens.STATE_SUCCESS, 0.07) if done else Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.76)
		var border := Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.36) if done else UiTokens.BORDER_SUBTLE
		UiDraw.round_rect(self, r, 18, bg, border, 1)

		# Left circular medallion
		var c := Vector2(44.0, size.y * 0.5)
		var ink := UiTokens.ACCENT_SUNSET if done else UiTokens.INK_MUTED
		if done:
			UiTokens.draw_radial_fan(self, c, 32.0, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.22), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), r.end.y, 20)
		draw_circle(c, 24.0, Pal.with_alpha(ink, 0.16))
		draw_arc(c, 23.5, 0.0, TAU, 28, Pal.with_alpha(ink, 0.68 if done else 0.36), 1.6, true)
		_draw_glyph(c, ink)

		# Right status/reward pill
		var badge_w := 56.0
		var badge_r := Rect2(size.x - 16.0 - badge_w, 16.0, badge_w, 28.0)
		if done:
			UiDraw.round_rect(self, badge_r, 14, Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.18), Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.52), 1)
			var ck := badge_r.get_center()
			draw_polyline(PackedVector2Array([ck + Vector2(-6, 0), ck + Vector2(-1, 5), ck + Vector2(7, -5)]), UiTokens.STATE_SUCCESS, 2.4, true)
		elif reward_coins > 0:
			UiDraw.round_rect(self, badge_r, 14, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.14), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.44), 1)
			draw_string(Typo.ui_semibold(), Vector2(badge_r.position.x, badge_r.position.y + Typo.baseline(Typo.ui_semibold(), 13, 28.0)), "+%d" % reward_coins, HORIZONTAL_ALIGNMENT_CENTER, badge_w, 13, UiTokens.ACCENT_SUNSET)

		# Center title, description, and mini progress bar
		var tx := 82.0
		var tw := maxf(80.0, badge_r.position.x - tx - 10.0)
		draw_string(Typo.ui_semibold(), Vector2(tx, 33.0), title_text, HORIZONTAL_ALIGNMENT_LEFT, tw, 18, UiTokens.INK_IVORY if done else UiTokens.INK_SECONDARY)
		draw_string(Typo.ui_regular(), Vector2(tx, 55.0), desc_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - tx - 18.0, 14, UiTokens.INK_MUTED)

		var bar_y := size.y - 20.0
		var frac := clampf(float(progress_val) / float(maxi(1, progress_max)), 0.0, 1.0)
		var count_txt := "%d / %d" % [progress_val, progress_max]
		var cw_txt := Typo.ui_semibold().get_string_size(count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 6.0
		var bar_w := maxf(40.0, size.x - tx - cw_txt - 24.0)
		UiDraw.round_rect(self, Rect2(tx, bar_y, bar_w, 6.0), 3, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.75))
		if frac > 0.005:
			UiDraw.round_rect(self, Rect2(tx, bar_y, maxf(6.0, bar_w * frac), 6.0), 3, UiTokens.STATE_SUCCESS if done else UiTokens.ACCENT_SUNSET)
		draw_string(Typo.ui_semibold(), Vector2(tx + bar_w + 8.0, bar_y + 7.0), count_txt, HORIZONTAL_ALIGNMENT_LEFT, cw_txt, 12, UiTokens.STATE_SUCCESS if done else UiTokens.INK_SECONDARY)

	func _draw_glyph(center: Vector2, ink: Color) -> void:
		match glyph:
			2, 8, 9:
				draw_arc(center, 10, 0.28, 5.2, 20, ink, 2.3, true)
				UiDraw.sparkle(self, center + Vector2(8, -6), 5.0 + float(glyph % 3) * 1.5, ink)
			3, 6, 14:
				draw_circle(center + Vector2(0, 5), 5 + glyph % 3, ink)
				for i in range(-1, 2):
					draw_circle(center + Vector2(i * 7, -4 - abs(i) * -2), 2.8, ink)
			5, 7, 10:
				draw_arc(center, 11, 0, TAU, 20, ink, 1.7, true)
				draw_line(center - Vector2(10, 0), center + Vector2(10, 0), ink, 1.6, true)
				draw_arc(center, 6 + glyph % 4, -PI / 2, PI / 2, 14, ink, 1.6, true)
			4, 11, 13:
				UiDraw.sparkle(self, center, 11.5, ink)
				draw_circle(center + Vector2(8, -8), 1.5 + float(glyph % 2), ink)
			15:
				draw_polyline(PackedVector2Array([center + Vector2(-11, -7), center + Vector2(10, -7), center + Vector2(5, 0), center + Vector2(7, 10), center + Vector2(-2, 10), center + Vector2(-4, 0)]), ink, 2.2, true)
			_:
				var rise := 5 + glyph % 7
				draw_polyline(PackedVector2Array([center + Vector2(-13, 3), center + Vector2(0, -rise), center + Vector2(12, 3), center + Vector2(8, 3), center + Vector2(8, 10), center + Vector2(-8, 10), center + Vector2(-8, 3)]), ink, 2.2, true)
