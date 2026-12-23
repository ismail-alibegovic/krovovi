class_name MainMenu
extends Control
## Redesigned 2D title screen: compact top utility bar (city atmosphere, coin
## wallet, quick audio/language controls), dramatic KROVOVI title crest,
## unobstructed moonlight rooftop showcase with the resting cat, hero Play
## actions (Endless & Journey), and a clean 4-tile bottom navigation dock.

signal journey_pressed
signal endless_pressed
signal collection_pressed
signal challenges_pressed
signal shop_pressed
signal daily_gift_pressed

const ROOF_DEF_PATH := "res://resources/rooftops/terracotta_wide.tres"

var _stage_aura: StageAura
var _stage: Node2D
var _roof: Rooftop
var _cat: Cat

var _city_pill: CityPill
var _overline: Label
var _overline_font_full: Font
var _overline_font_narrow: Font
var _city_full_text: String = "SARAJEVO · DUSK"
var _city_short_text: String = "SARAJEVO"
var _wallet_chip: WalletChip
var _music_btn: SoftButton
var _sfx_btn: SoftButton
var _lang_btn: SoftButton

var _wordmark_font: Font
var _wordmark: Label
var _crest_divider: CrestDivider
var _subtitle: Label
var _best_chip: BestChip

## Primary hero actions.
var _endless_btn: SoftButton
## The Journey button (it took the Classic button's place).
var _play_btn: SoftButton
## One quiet line under Journey: "0 / 180 stars · 0 / 60 levels".
var _journey_note: Label

## Bottom 4-tile navigation dock.
var _dock: NavDock
var _collection_btn: SoftButton
var _challenge_btn: SoftButton
var _shop_btn: SoftButton
var _gift_btn: SoftButton

var safe_top := 52.0
var safe_bottom := 36.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_stage()
	_build_ui()
	Loc.language_changed.connect(_on_language_changed)
	Save.best_changed.connect(_on_best_changed)
	Save.setting_changed.connect(_on_setting_changed)
	resized.connect(_layout)
	refresh()
	_layout()


func _build_stage() -> void:
	_stage_aura = StageAura.new()
	_stage_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_aura)

	_stage = Node2D.new()
	_stage.name = "Stage"
	add_child(_stage)
	var def: RooftopDef = load(ROOF_DEF_PATH)
	var geo := RooftopGeometry.new(def, Vector2.ZERO, 0)
	_roof = Rooftop.new()
	_roof.name = "MenuRoof"
	_stage.add_child(_roof)
	_roof.setup(geo)
	_cat = Cat.new()
	_cat.name = "RestingCat"
	_cat.z_index = 20
	_cat.set_state(Cat.State.RESTING)
	_stage.add_child(_cat)
	_cat.position = Iso.project(geo.landing_center) + Vector2(2.0, -2.0)
	# The resting cat looks out over the old town, toward the setting sun.
	_cat.snap_facing(1.0)


func _build_ui() -> void:
	# --- Top utility bar ---------------------------------------------------
	_city_pill = CityPill.new()
	_city_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_city_pill)
	_overline_font_full = Typo.with_spacing(Typo.ui_semibold(), 3.0)
	_overline_font_narrow = Typo.with_spacing(Typo.ui_semibold(), 0.6)
	_overline = Typo.label("SARAJEVO · DUSK", _overline_font_full, 17, Pal.with_alpha(Pal.AMBER, 0.96), HORIZONTAL_ALIGNMENT_LEFT, false)
	_overline.clip_text = true
	_city_pill.add_child(_overline)

	_wallet_chip = WalletChip.new()
	_wallet_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wallet_chip)

	_music_btn = SoftButton.new()
	_music_btn.name = "MusicToggle"
	_music_btn.kind = SoftButton.Kind.ICON
	_music_btn.icon_name = "music"
	_music_btn.custom_minimum_size = Vector2(52, 52)
	_music_btn.pressed.connect(func() -> void: Save.set_value("music_on", not bool(Save.get_value("music_on"))))
	add_child(_music_btn)

	_sfx_btn = SoftButton.new()
	_sfx_btn.name = "SfxToggle"
	_sfx_btn.kind = SoftButton.Kind.ICON
	_sfx_btn.icon_name = "sfx"
	_sfx_btn.custom_minimum_size = Vector2(52, 52)
	_sfx_btn.pressed.connect(func() -> void: Save.set_value("sfx_on", not bool(Save.get_value("sfx_on"))))
	add_child(_sfx_btn)

	_lang_btn = SoftButton.new()
	_lang_btn.name = "LangToggle"
	_lang_btn.kind = SoftButton.Kind.SECONDARY
	_lang_btn.font_size = 19
	_lang_btn.custom_minimum_size = Vector2(66, 48)
	_lang_btn.pressed.connect(func() -> void: Loc.toggle_language())
	add_child(_lang_btn)

	# --- Title crest -------------------------------------------------------
	_wordmark_font = Typo.with_spacing(Typo.wordmark(), 4.5)
	_wordmark = Typo.label("KROVOVI", _wordmark_font, 126, Pal.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	_wordmark.add_theme_color_override("font_shadow_color", Pal.with_alpha(Pal.DEEP_NAVY, 0.62))
	_wordmark.add_theme_constant_override("shadow_offset_y", 7)
	_wordmark.add_theme_constant_override("shadow_outline_size", 24)
	add_child(_wordmark)

	_crest_divider = CrestDivider.new()
	_crest_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crest_divider)

	_subtitle = Typo.label("ROOFTOPS", Typo.with_spacing(Typo.ui_medium(), 10.0), 22, Pal.with_alpha(Pal.CREAM, 0.90), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_subtitle)

	_best_chip = BestChip.new()
	_best_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_best_chip)

	# --- Hero Play actions -------------------------------------------------
	_endless_btn = SoftButton.new()
	_endless_btn.name = "Endless"
	_endless_btn.kind = SoftButton.Kind.PRIMARY
	_endless_btn.lead_icon = "play"
	_endless_btn.font_size = 31
	_endless_btn.corner_radius_override = 24
	_endless_btn.sound = "ui_confirm"
	_endless_btn.pressed.connect(func() -> void: endless_pressed.emit())
	add_child(_endless_btn)

	_play_btn = SoftButton.new()
	_play_btn.name = "Journey"
	_play_btn.kind = SoftButton.Kind.SECONDARY
	_play_btn.lead_icon = "compass"
	_play_btn.font_size = 29
	_play_btn.corner_radius_override = 24
	_play_btn.sound = "ui_confirm"
	_play_btn.pressed.connect(func() -> void: journey_pressed.emit())
	add_child(_play_btn)

	_journey_note = Typo.label("", Typo.ui_medium(), 18, Pal.with_alpha(Pal.CREAM, 0.78), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_journey_note)

	# --- Bottom 4-tile navigation dock -------------------------------------
	_dock = NavDock.new()
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dock)

	_collection_btn = _make_dock_tile("Collection", "bag", func(): collection_pressed.emit())
	_challenge_btn = _make_dock_tile("Challenges", "trophy", func(): challenges_pressed.emit())
	_shop_btn = _make_dock_tile("Shop", "shop", func(): shop_pressed.emit())
	_gift_btn = _make_dock_tile("DailyGift", "gift", func(): daily_gift_pressed.emit())


func _make_dock_tile(btn_name: String, icon: String, callback: Callable) -> SoftButton:
	var b := SoftButton.new()
	b.name = btn_name
	b.kind = SoftButton.Kind.SECONDARY
	b.tile_mode = true
	b.lead_icon = icon
	b.font_size = 18
	b.corner_radius_override = 18
	b.custom_minimum_size = Vector2(64, 64)
	b.pressed.connect(callback)
	_dock.add_child(b)
	return b


## Drop keyboard focus before the menu is hidden so Space (the jump key) can
## never activate the hidden Play button during gameplay.
func release_menu_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func refresh() -> void:
	_city_short_text = Loc.t("collection.item." + Collection.selected("city")).to_upper()
	_city_full_text = _city_short_text + " · " + Loc.t("collection.dusk")
	_wallet_chip.coins = Collection.balance()
	_wallet_chip.queue_redraw()
	var music_on := bool(Save.get_value("music_on"))
	var sfx_on := bool(Save.get_value("sfx_on"))
	_music_btn.icon_name = "music" if music_on else "music_off"
	_music_btn.tooltip_text = Loc.t("a11y.music")
	_sfx_btn.icon_name = "sfx" if sfx_on else "sfx_off"
	_sfx_btn.tooltip_text = Loc.t("a11y.effects")
	_lang_btn.text = Loc.t("lang." + Loc.language)
	_lang_btn.tooltip_text = Loc.t("a11y.language")

	_collection_btn.text = Loc.t("collection.heading")
	_challenge_btn.text = Loc.t("challenge.menu")
	_shop_btn.text = Loc.t("shop.menu")
	_shop_btn.visible = Monetization.shop_enabled()
	var gift_st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
	var can_claim := bool(gift_st.can_claim)
	_gift_btn.text = Loc.t("daily_gift.menu_ready" if can_claim else "daily_gift.menu")
	_gift_btn.kind = SoftButton.Kind.ON if can_claim else SoftButton.Kind.SECONDARY
	_gift_btn.badge_dot = can_claim

	_cat.set_costume(Collection.selected("cat"), Collection.selected("scarf"))
	_roof.def = CollectionCatalog.dress_roof(_roof.geometry.def, Collection.selected("city"))
	_roof.queue_redraw()
	_subtitle.text = Loc.t("brand.subtitle")
	_endless_btn.text = Loc.t("menu.endless")
	_endless_btn.tooltip_text = Loc.t("menu.endless")
	_play_btn.text = Loc.t("menu.journey")
	_play_btn.tooltip_text = Loc.t("a11y.journey")
	var journey := Collection.journey()
	_journey_note.text = Loc.t("menu.journey_progress", [JourneyBook.total_stars(journey), JourneyBook.total_max_stars(), JourneyBook.total_cleared(journey), JourneyBook.total_levels()])
	_best_chip.caption = Loc.t("menu.endless_best").to_upper()
	_best_chip.value = Save.best_score("endless")
	_best_chip.queue_redraw()
	_layout()


func _on_language_changed(_lang: String) -> void:
	refresh()


func _on_best_changed(_best: int) -> void:
	_best_chip.value = Save.best_score("endless")
	_best_chip.queue_redraw()


func _on_setting_changed(_key: String, _value: Variant) -> void:
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _wordmark != null:
		_wordmark.modulate = Color(1, 1, 1, 0.96 + 0.04 * sin(_t * 1.1))
	if _stage_aura != null:
		_stage_aura.time = _t
		_stage_aura.queue_redraw()


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or _wordmark == null:
		return
	var cx := w * 0.5
	var pad := clampf(w * 0.045, 18.0, 32.0)
	var top_bar_y := maxf(24.0, safe_top - 10.0)

	# --- Top Utility Bar ---------------------------------------------------
	# Narrow phones use slightly tighter controls and a shorter city pill so
	# nothing collides; both variants keep a >= 42 px touch target.
	var compact := w < 540.0
	var btn_sz := 42.0 if compact else 50.0
	var lang_w := 48.0 if compact else 62.0
	var wallet_w := 84.0 if compact else 104.0
	var wallet_h := 38.0 if compact else 42.0
	var right_x := w - pad
	_lang_btn.custom_minimum_size = Vector2(lang_w, btn_sz)
	_lang_btn.size = Vector2(lang_w, btn_sz)
	_lang_btn.position = Vector2(right_x - lang_w, top_bar_y)
	right_x -= lang_w + (4.0 if compact else 6.0)
	_sfx_btn.custom_minimum_size = Vector2(btn_sz, btn_sz)
	_sfx_btn.size = Vector2(btn_sz, btn_sz)
	_sfx_btn.position = Vector2(right_x - btn_sz, top_bar_y)
	right_x -= btn_sz + (3.0 if compact else 4.0)
	_music_btn.custom_minimum_size = Vector2(btn_sz, btn_sz)
	_music_btn.size = Vector2(btn_sz, btn_sz)
	_music_btn.position = Vector2(right_x - btn_sz, top_bar_y)
	right_x -= btn_sz + (5.0 if compact else 8.0)

	_wallet_chip.size = Vector2(wallet_w, wallet_h)
	_wallet_chip.position = Vector2(right_x - wallet_w, top_bar_y + (btn_sz - wallet_h) * 0.5)
	_wallet_chip.queue_redraw()

	# Show "CITY · DUSK" when it fits, else just the city name, else hide the
	# atmosphere pill entirely rather than letting it overlap the controls.
	var city_avail := _wallet_chip.position.x - 8.0 - pad
	var city_text := ""
	var city_w := 0.0
	var city_fs := 17
	var city_font := _overline_font_full
	var city_text_x := 28.0
	var city_right_pad := 10.0
	if not compact:
		var full_w := _overline_font_full.get_string_size(_city_full_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		if city_text_x + full_w + city_right_pad <= city_avail:
			city_text = _city_full_text
			city_w = minf(260.0, city_text_x + full_w + city_right_pad)
	if city_text == "":
		city_fs = 12
		city_font = _overline_font_narrow
		city_text_x = 24.0
		city_right_pad = 8.0
		var short_w := _overline_font_narrow.get_string_size(_city_short_text, HORIZONTAL_ALIGNMENT_LEFT, -1, city_fs).x
		if city_text_x + short_w + city_right_pad <= city_avail:
			city_text = _city_short_text
			city_w = city_text_x + short_w + city_right_pad
	_city_pill.visible = city_text != ""
	_overline.visible = city_text != ""
	if city_text != "":
		_city_pill.size = Vector2(city_w, 38.0)
		_city_pill.position = Vector2(pad, top_bar_y + (btn_sz - _city_pill.size.y) * 0.5)
		_overline.text = city_text
		_overline.add_theme_font_override("font", city_font)
		_overline.add_theme_font_size_override("font_size", city_fs)
		_overline.position = Vector2(city_text_x, 0.0)
		_overline.size = Vector2(maxf(0.0, city_w - city_text_x - 4.0), _city_pill.size.y)
		_overline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# --- Title Crest -------------------------------------------------------
	var title_top := top_bar_y + 62.0
	var max_wm_w := w - pad * 2.0
	var wm_size := 126
	var measured := _wordmark_font.get_string_size("KROVOVI", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x
	if measured > max_wm_w:
		wm_size = int(floor(float(wm_size) * max_wm_w / measured))
	if _wordmark.get_theme_font_size("font_size") != wm_size:
		_wordmark.add_theme_font_size_override("font_size", wm_size)
	var wm_h := float(wm_size) * 1.12
	_wordmark.position = Vector2(0, title_top)
	_wordmark.size = Vector2(w, wm_h)

	var sub_y := title_top + wm_h + 2.0
	_subtitle.position = Vector2(0, sub_y)
	_subtitle.size = Vector2(w, 30.0)
	_crest_divider.position = Vector2(pad, sub_y)
	_crest_divider.size = Vector2(w - pad * 2.0, 30.0)
	_crest_divider.gap_half = maxf(88.0, _subtitle.get_minimum_size().x * 0.56)
	_crest_divider.queue_redraw()

	var chip_size := Vector2(minf(300.0, w - pad * 2.0), 44.0)
	_best_chip.size = chip_size
	_best_chip.position = Vector2(cx - chip_size.x * 0.5, sub_y + 38.0)

	# --- Bottom Navigation Dock --------------------------------------------
	var bottom_pad := maxf(20.0, safe_bottom - 8.0)
	var dock_w := minf(w - pad * 2.0, 620.0)
	var dock_h := 94.0
	var dock_y := h - bottom_pad - dock_h
	_dock.position = Vector2(cx - dock_w * 0.5, dock_y)
	_dock.size = Vector2(dock_w, dock_h)

	var tiles: Array[SoftButton] = [_collection_btn, _challenge_btn]
	if _shop_btn.visible:
		tiles.append(_shop_btn)
	tiles.append(_gift_btn)
	var inner_pad := 8.0
	var tile_gap := 6.0
	var tile_w := (dock_w - inner_pad * 2.0 - tile_gap * float(tiles.size() - 1)) / float(tiles.size())
	var tile_h := dock_h - inner_pad * 2.0
	var tile_fs := 14 if tile_w < 120.0 else (16 if tile_w < 145.0 else 18)
	for i in tiles.size():
		var b := tiles[i]
		b.font_size = tile_fs
		b.custom_minimum_size = Vector2(tile_w, tile_h)
		b.position = Vector2(inner_pad + float(i) * (tile_w + tile_gap), inner_pad)
		b.size = Vector2(tile_w, tile_h)

	# --- Hero Play Actions (above the dock) --------------------------------
	var hero_w := minf(w - pad * 2.0, 440.0)
	_journey_note.size = Vector2(w - 32.0, 26.0)
	_journey_note.position = Vector2(16.0, dock_y - 34.0)

	_play_btn.size = Vector2(hero_w, 72.0)
	_play_btn.position = Vector2(cx - hero_w * 0.5, _journey_note.position.y - 80.0)

	_endless_btn.size = Vector2(hero_w, 78.0)
	_endless_btn.position = Vector2(cx - hero_w * 0.5, _play_btn.position.y - 90.0)

	# --- Center 2D Rooftop Hero Stage --------------------------------------
	var stage_top := _best_chip.position.y + _best_chip.size.y + 8.0
	var stage_bot := _endless_btn.position.y - 8.0
	var stage_y := (stage_top + stage_bot) * 0.5 + 18.0
	_stage.position = Vector2(cx, stage_y)
	var avail_stage_h := maxf(180.0, stage_bot - stage_top)
	var s := clampf(minf((w - 56.0) / 440.0, avail_stage_h / 260.0), 0.78, 1.18)
	_stage.scale = Vector2(s, s)
	_stage_aura.position = Vector2.ZERO
	_stage_aura.size = size
	_stage_aura.center = Vector2(cx, stage_y - 26.0 * s)
	_stage_aura.radius = 158.0 * s


# ---------------------------------------------------------------------------
class StageAura:
	extends Control
	var center := Vector2(360, 560)
	var radius := 160.0
	var time := 0.0

	func _draw() -> void:
		# Soft warm lantern-moon halo behind the resting cat & rooftop.
		for i in 5:
			var f := float(i + 1) / 5.0
			var r := radius * (0.45 + f * 0.78)
			var a := (1.0 - f) * 0.075
			draw_circle(center, r, Pal.with_alpha(Pal.AMBER, a))
		# Gentle floating dusk fireflies around the rooftop stage.
		for k in 9:
			var seed_a := float(k) * 1.37
			var px := center.x + sin(time * (0.42 + float(k % 3) * 0.14) + seed_a) * radius * (0.55 + float(k % 4) * 0.16)
			var py := center.y + cos(time * (0.35 + float(k % 2) * 0.16) + seed_a * 1.4) * radius * 0.55
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(time * 2.2 + seed_a * 2.1))
			draw_circle(Vector2(px, py), 5.0, Pal.with_alpha(Pal.AMBER, 0.14 * tw))
			draw_circle(Vector2(px, py), 2.1, Pal.with_alpha(Pal.CREAM, 0.75 * tw))


class CityPill:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, int(size.y * 0.5), Pal.with_alpha(Pal.MIDNIGHT, 0.72), Pal.with_alpha(Pal.AMBER, 0.32), 1)
		# Warm lantern dot on the left.
		var dot_x := 16.0 if size.x >= 150.0 else 14.0
		draw_circle(Vector2(dot_x, size.y * 0.5), 5.0, Pal.with_alpha(Pal.AMBER, 0.28))
		draw_circle(Vector2(dot_x, size.y * 0.5), 2.6, Pal.AMBER)


class WalletChip:
	extends Control
	var coins: int = 0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, int(size.y * 0.5), Pal.with_alpha(Pal.MIDNIGHT, 0.78), Pal.with_alpha(Pal.AMBER, 0.45), 1)
		var narrow := size.x < 94.0
		var cc_x := 16.0 if narrow else 20.0
		var cc := Vector2(cc_x, size.y * 0.5)
		var cc_r := 8.2 if narrow else 9.5
		draw_circle(cc, cc_r, Pal.AMBER)
		draw_circle(cc, cc_r * 0.65, Pal.mix(Pal.AMBER, Pal.CREAM, 0.38))
		draw_circle(cc, cc_r * 0.32, Pal.AMBER.darkened(0.18))
		var f: Font = Typo.ui_semibold()
		var fs := 17 if narrow else 20
		var tx := 29.0 if narrow else 34.0
		var txt := str(coins)
		var base := Typo.baseline(f, fs, size.y)
		draw_string(f, Vector2(tx, base), txt, HORIZONTAL_ALIGNMENT_LEFT, size.x - tx - 6.0, fs, Pal.CREAM)


class CrestDivider:
	extends Control
	var gap_half := 92.0

	func _draw() -> void:
		var cy := size.y * 0.5
		var cx := size.x * 0.5
		var left_end := cx - gap_half
		var right_start := cx + gap_half
		if left_end > 24.0:
			draw_line(Vector2(20.0, cy), Vector2(left_end, cy), Pal.with_alpha(Pal.AMBER, 0.45), 1.5, true)
			UiDraw.diamond(self, Vector2(left_end + 6.0, cy), 4.0, Pal.with_alpha(Pal.AMBER, 0.85))
		if right_start < size.x - 24.0:
			draw_line(Vector2(right_start, cy), Vector2(size.x - 20.0, cy), Pal.with_alpha(Pal.AMBER, 0.45), 1.5, true)
			UiDraw.diamond(self, Vector2(right_start - 6.0, cy), 4.0, Pal.with_alpha(Pal.AMBER, 0.85))


class BestChip:
	extends Control
	var value: int = 0
	var caption: String = "BEST"

	func _draw() -> void:
		var h := size.y
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.soft_shadow(self, r.grow(-4.0), int(h * 0.5), Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.38), 8.0, 2)
		UiDraw.round_rect(self, r, int(h * 0.5), Pal.with_alpha(Pal.MIDNIGHT, 0.72), Pal.with_alpha(Pal.AMBER, 0.38), 1)
		var f_cap: Font = Typo.with_spacing(Typo.ui_medium(), 2.0)
		var f_num: Font = Typo.ui_semibold()
		var cap_size := f_cap.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		var num_text := str(value) if value > 0 else "—"
		var num_size := f_num.get_string_size(num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25)
		var total := 20.0 + 10.0 + cap_size.x + 12.0 + num_size.x
		var x := (size.x - total) * 0.5
		UiDraw.star(self, Vector2(x + 8.0, h * 0.5), 8.5, Pal.AMBER)
		var base_cap := Typo.baseline(f_cap, 17, h) - 1.0
		draw_string(f_cap, Vector2(x + 24.0, base_cap), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Pal.with_alpha(Pal.CREAM, 0.74))
		var base_num := Typo.baseline(f_num, 25, h)
		draw_string(f_num, Vector2(x + 24.0 + cap_size.x + 12.0, base_num), num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Pal.AMBER if value > 0 else Pal.with_alpha(Pal.CREAM, 0.6))


class NavDock:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.soft_shadow(self, r.grow(-4.0), 26, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.55), 14.0, 3)
		UiDraw.round_rect(self, r, 26, Pal.with_alpha(Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.35), 0.76), Pal.with_alpha(Pal.CREAM, 0.16), 1)
		draw_line(Vector2(28, 2), Vector2(size.x - 28, 2), Pal.with_alpha(Pal.AMBER, 0.24), 1.5, true)
