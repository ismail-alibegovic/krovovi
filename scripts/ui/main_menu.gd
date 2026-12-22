class_name MainMenu
extends Control
## Title screen: the KROVOVI wordmark over the living dusk city, the black cat
## resting on a terracotta rooftop, Endless and Journey, personal best, and
## compact sound and language settings. Classic and Bonus live in the Journey
## chapter screen.

signal journey_pressed
signal endless_pressed
signal collection_pressed
signal challenges_pressed
signal shop_pressed
signal daily_gift_pressed

const ROOF_DEF_PATH := "res://resources/rooftops/terracotta_wide.tres"

var _stage: Node2D
var _roof: Rooftop
var _cat: Cat

var _overline: Label
var _wordmark_font: Font
var _wordmark: Label
var _subtitle: Label
var _best_chip: BestChip
## The Journey button (it took the Classic button's place).
var _play_btn: SoftButton
var _endless_btn: SoftButton
## One quiet line under Journey: "Sarajevo · 4 / 15 stars".
var _journey_note: Label
var _collection_btn: SoftButton
var _challenge_btn: SoftButton
var _shop_btn: SoftButton
var _gift_btn: SoftButton
var safe_top := 52.0
var safe_bottom := 36.0
var _panel: MenuPanel
var _settings: SettingsPanel
var _t: float = 0.0

const TOP_TITLE := 92.0
const BOTTOM_MARGIN := 24.0
const PANEL_SIZE := Vector2(372.0, 196.0)
const JOURNEY_SIZE := Vector2(404.0, 72.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_stage()
	_build_ui()
	Loc.language_changed.connect(_on_language_changed)
	Save.best_changed.connect(_on_best_changed)
	resized.connect(_layout)
	refresh()
	_layout()


func _build_stage() -> void:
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
	_cat.facing = 1.0


func _build_ui() -> void:
	_overline = Typo.label("SARAJEVO · DUSK", Typo.with_spacing(Typo.ui_medium(), 5.0), 21, Pal.with_alpha(Pal.AMBER, 0.95), HORIZONTAL_ALIGNMENT_CENTER, false)
	add_child(_overline)

	_wordmark_font = Typo.with_spacing(Typo.wordmark(), 4.0)
	_wordmark = Typo.label("KROVOVI", _wordmark_font, 128, Pal.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	_wordmark.add_theme_color_override("font_shadow_color", Pal.with_alpha(Pal.DEEP_NAVY, 0.5))
	_wordmark.add_theme_constant_override("shadow_offset_y", 6)
	_wordmark.add_theme_constant_override("shadow_outline_size", 22)
	add_child(_wordmark)

	_subtitle = Typo.label("ROOFTOPS", Typo.with_spacing(Typo.ui_medium(), 11.0), 25, Pal.with_alpha(Pal.CREAM, 0.86), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_subtitle)

	_collection_btn = SoftButton.new()
	_collection_btn.name = "Collection"
	_collection_btn.custom_minimum_size = Vector2(210, 56)
	_collection_btn.kind = SoftButton.Kind.SECONDARY
	_collection_btn.font_size = 22
	_collection_btn.pressed.connect(func(): collection_pressed.emit())
	add_child(_collection_btn)
	_challenge_btn = SoftButton.new()
	_challenge_btn.name = "Challenges"
	_challenge_btn.custom_minimum_size = Vector2(210, 56)
	_challenge_btn.kind = SoftButton.Kind.SECONDARY
	_challenge_btn.font_size = 22
	_challenge_btn.pressed.connect(func(): challenges_pressed.emit())
	add_child(_challenge_btn)
	_shop_btn = SoftButton.new()
	_shop_btn.name = "Shop"
	_shop_btn.custom_minimum_size = Vector2(210, 52)
	_shop_btn.kind = SoftButton.Kind.SECONDARY
	_shop_btn.font_size = 21
	_shop_btn.pressed.connect(func(): shop_pressed.emit())
	add_child(_shop_btn)
	_gift_btn = SoftButton.new()
	_gift_btn.name = "DailyGift"
	_gift_btn.custom_minimum_size = Vector2(210, 52)
	_gift_btn.kind = SoftButton.Kind.SECONDARY
	_gift_btn.font_size = 21
	_gift_btn.pressed.connect(func(): daily_gift_pressed.emit())
	add_child(_gift_btn)

	_best_chip = BestChip.new()
	_best_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_best_chip)

	_endless_btn = SoftButton.new()
	_endless_btn.name = "Endless"
	_endless_btn.kind = SoftButton.Kind.PRIMARY
	_endless_btn.font_size = 30
	_endless_btn.sound = "ui_confirm"
	_endless_btn.pressed.connect(func() -> void: endless_pressed.emit())
	add_child(_endless_btn)
	_play_btn = SoftButton.new()
	_play_btn.name = "Journey"
	_play_btn.kind = SoftButton.Kind.SECONDARY
	_play_btn.font_size = 35
	_play_btn.sound = "ui_confirm"
	_play_btn.custom_minimum_size = JOURNEY_SIZE
	_play_btn.tooltip_text = Loc.t("a11y.journey")
	_play_btn.pressed.connect(func() -> void: journey_pressed.emit())
	add_child(_play_btn)
	_journey_note = Typo.label("", Typo.ui_medium(), 19, Pal.with_alpha(Pal.CREAM, 0.79), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_journey_note)

	_panel = MenuPanel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_settings = SettingsPanel.new()
	_settings.setup(["music_on", "sfx_on", "language"])
	_panel.add_child(_settings)


## Drop keyboard focus before the menu is hidden so Space (the jump key) can
## never activate the hidden Play button during gameplay.
func release_menu_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func refresh() -> void:
	_overline.text = Loc.t("collection.item." + Collection.selected("city")).to_upper() + " · " + Loc.t("collection.dusk")
	_collection_btn.text = Loc.t("collection.menu", [Collection.balance()])
	_challenge_btn.text = Loc.t("challenge.menu")
	_shop_btn.text = Loc.t("shop.menu")
	_shop_btn.visible = Monetization.shop_enabled()
	var gift_st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
	var can_claim := bool(gift_st.can_claim)
	_gift_btn.text = Loc.t("daily_gift.menu_ready" if can_claim else "daily_gift.menu")
	_gift_btn.kind = SoftButton.Kind.ON if can_claim else SoftButton.Kind.SECONDARY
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


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# Gentle breathing of the wordmark shadow so the title feels alive.
	if _wordmark != null:
		_wordmark.modulate = Color(1, 1, 1, 0.96 + 0.04 * sin(_t * 1.1))


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or _wordmark == null:
		return
	var cx := w * 0.5
	var top := maxf(TOP_TITLE, safe_top + 20.0)
	_overline.position = Vector2(0, top)
	_overline.size = Vector2(w, 28)
	var wm_h := 148.0
	# Fit the wordmark to the screen width (it stays on one line on every phone).
	var max_wm_w := w - 44.0
	var wm_size := 128
	var measured := _wordmark_font.get_string_size("KROVOVI", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x
	if measured > max_wm_w:
		wm_size = int(floor(float(wm_size) * max_wm_w / measured))
	if _wordmark.get_theme_font_size("font_size") != wm_size:
		_wordmark.add_theme_font_size_override("font_size", wm_size)
	_wordmark.position = Vector2(0, top + 18.0)
	_wordmark.size = Vector2(w, wm_h)
	_subtitle.position = Vector2(0, top + 172.0)
	_subtitle.size = Vector2(w, 34)
	var chip_size := Vector2(318, 50)
	_best_chip.size = chip_size
	_best_chip.position = Vector2(cx - chip_size.x * 0.5, top + 216.0)
	var small_button_width := clampf((w - 54.0) * 0.5, 124.0, 210.0)
	_collection_btn.custom_minimum_size.x = small_button_width
	_challenge_btn.custom_minimum_size.x = small_button_width
	_collection_btn.size = Vector2(small_button_width, 54)
	_collection_btn.position = Vector2(cx - small_button_width - 5.0, top + 272.0)
	_challenge_btn.size = Vector2(small_button_width, 54)
	_challenge_btn.position = Vector2(cx + 5.0, top + 272.0)
	_shop_btn.custom_minimum_size.x = small_button_width
	_gift_btn.custom_minimum_size.x = small_button_width
	_shop_btn.size = Vector2(small_button_width, 50)
	_gift_btn.size = Vector2(small_button_width, 50)
	if _shop_btn.visible:
		_shop_btn.position = Vector2(cx - small_button_width - 5.0, top + 330.0)
		_gift_btn.position = Vector2(cx + 5.0, top + 330.0)
	else:
		_gift_btn.position = Vector2(cx - small_button_width * 0.5, top + 330.0)

	# Bottom block: Play, then the settings panel.
	var panel_pos := Vector2(cx - PANEL_SIZE.x * 0.5, h - maxf(BOTTOM_MARGIN, safe_bottom - 12.0) - PANEL_SIZE.y)
	_panel.position = panel_pos
	_panel.size = PANEL_SIZE
	_settings.position = Vector2(18, 12)
	_settings.size = PANEL_SIZE - Vector2(36, 24)
	_journey_note.size = Vector2(w - 32.0, 30.0)
	_journey_note.position = Vector2(16.0, panel_pos.y - 37.0)
	_play_btn.size = JOURNEY_SIZE
	_play_btn.position = Vector2(cx - JOURNEY_SIZE.x * 0.5, _journey_note.position.y - 80.0)
	_endless_btn.size = Vector2(404, 76)
	_endless_btn.position = Vector2(cx - 202.0, _play_btn.position.y - 88.0)

	# Keep the showcase roof clear of the compact route control.
	var title_bottom := top + 382.0
	var stage_y := (title_bottom + _endless_btn.position.y) * 0.5 + 24.0
	_stage.position = Vector2(cx, stage_y)
	var s := clampf((w - 64.0) / 480.0, 0.78, 1.08)
	_stage.scale = Vector2(s, s)


# ---------------------------------------------------------------------------
class BestChip:
	extends Control
	var value: int = 0
	var caption: String = "BEST"

	func _draw() -> void:
		var h := size.y
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.soft_shadow(self, r.grow(-4.0), int(h * 0.5), Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.35), 8.0, 2)
		UiDraw.round_rect(self, r, int(h * 0.5), Pal.with_alpha(Pal.MIDNIGHT, 0.66), Pal.with_alpha(Pal.AMBER, 0.34), 1)
		var f_cap: Font = Typo.with_spacing(Typo.ui_medium(), 2.0)
		var f_num: Font = Typo.ui_semibold()
		var cap_size := f_cap.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
		var num_text := str(value) if value > 0 else "—"
		var num_size := f_num.get_string_size(num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
		var total := 22.0 + 12.0 + cap_size.x + 14.0 + num_size.x
		var x := (size.x - total) * 0.5
		UiDraw.star(self, Vector2(x + 9.0, h * 0.5), 9.5, Pal.AMBER)
		var base_cap := Typo.baseline(f_cap, 19, h) - 1.0
		draw_string(f_cap, Vector2(x + 26.0, base_cap), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Pal.with_alpha(Pal.CREAM, 0.72))
		var base_num := Typo.baseline(f_num, 28, h)
		draw_string(f_num, Vector2(x + 26.0 + cap_size.x + 14.0, base_num), num_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.AMBER if value > 0 else Pal.with_alpha(Pal.CREAM, 0.6))


class MenuPanel:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 30, Pal.with_alpha(Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.3), 0.62), Pal.with_alpha(Pal.CREAM, 0.11), 1)
		draw_line(Vector2(30, 2), Vector2(size.x - 30, 2), Pal.with_alpha(Pal.CREAM, 0.12), 1.5, true)
