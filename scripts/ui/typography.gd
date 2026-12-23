class_name Typo
extends RefCounted
## Shared typography helpers. Fraunces (variable display serif) gives the
## KROVOVI wordmark and headings their character; Poppins keeps scores and
## buttons crisp on small screens. Fonts are used as separate resources so the
## UI reads consistently everywhere.

const DISPLAY_PATH := "res://assets/fonts/Fraunces-Variable.ttf"
const UI_REGULAR_PATH := "res://assets/fonts/Poppins-Regular.ttf"
const UI_MEDIUM_PATH := "res://assets/fonts/Poppins-Medium.ttf"
const UI_SEMIBOLD_PATH := "res://assets/fonts/Poppins-SemiBold.ttf"
const HAND_PATH := "res://assets/fonts/Caveat-Variable.ttf"
## Subset of Noto Sans Symbols 2 (SIL OFL) covering ★ ☆ ✦ ✓ etc. The Latin UI
## fonts do not carry these glyphs; native platforms fall back to system fonts
## but the Web export has no system font access, so labels would show tofu.
const SYMBOLS_PATH := "res://assets/fonts/KrovoviSymbols.ttf"

static var _cache: Dictionary = {}


static func _fallbacks() -> Array[Font]:
	if not _cache.has("_fallbacks"):
		var arr: Array[Font] = [load(SYMBOLS_PATH)]
		_cache["_fallbacks"] = arr
	return _cache["_fallbacks"]


static func _tag(tag_name: String) -> int:
	if not _cache.has("_tag_" + tag_name):
		var bytes := tag_name.to_ascii_buffer()
		var tag := 0
		for i in 4:
			tag = (tag << 8) | (bytes[i] if i < bytes.size() else 32)
		_cache["_tag_" + tag_name] = tag
	return _cache["_tag_" + tag_name]


static func display(wght: float = 700.0, opsz: float = 120.0, soft: float = 25.0, wonk: float = 1.0) -> FontVariation:
	var key := "display_%.0f_%.0f_%.0f_%.0f" % [wght, opsz, soft, wonk]
	if _cache.has(key):
		return _cache[key]
	var base: Font = load(DISPLAY_PATH)
	var fv := FontVariation.new()
	fv.base_font = base
	var axes := {}
	axes[_tag("wght")] = wght
	axes[_tag("opsz")] = opsz
	axes[_tag("SOFT")] = soft
	axes[_tag("WONK")] = wonk
	fv.variation_opentype = axes
	fv.fallbacks = _fallbacks()
	_cache[key] = fv
	return fv


static func wordmark() -> FontVariation:
	return display(800.0, 144.0, 34.0, 1.0)


static func heading() -> FontVariation:
	return display(680.0, 110.0, 20.0, 1.0)


static func heading_soft() -> FontVariation:
	return display(560.0, 80.0, 50.0, 0.0)


## Handwriting (Caveat) for the travel journal and postcard letters.
static func hand(wght: float = 500.0) -> FontVariation:
	var key := "hand_%.0f" % wght
	if not _cache.has(key):
		var fv := FontVariation.new()
		fv.base_font = load(HAND_PATH)
		fv.variation_opentype = {_tag("wght"): wght}
		fv.fallbacks = _fallbacks()
		_cache[key] = fv
	return _cache[key]


static func ui_regular() -> Font:
	if not _cache.has("ui_regular"):
		var f: FontFile = load(UI_REGULAR_PATH)
		f.fallbacks = _fallbacks()
		_cache["ui_regular"] = f
	return _cache["ui_regular"]


static func ui_medium() -> Font:
	if not _cache.has("ui_medium"):
		var f: FontFile = load(UI_MEDIUM_PATH)
		f.fallbacks = _fallbacks()
		_cache["ui_medium"] = f
	return _cache["ui_medium"]


static func ui_semibold() -> Font:
	if not _cache.has("ui_semibold"):
		var f: FontFile = load(UI_SEMIBOLD_PATH)
		f.fallbacks = _fallbacks()
		_cache["ui_semibold"] = f
	return _cache["ui_semibold"]


## Returns a variation of [param base] with tracking (letter spacing) in pixels.
static func with_spacing(base: Font, glyphs: float, wght: float = 0.0) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = int(round(glyphs))
	if wght > 0.0:
		fv.variation_opentype = {_tag("wght"): wght}
	fv.fallbacks = _fallbacks()
	return fv


## Baseline y that vertically centres a single line of text in [param height].
static func baseline(font: Font, font_size: int, height: float) -> float:
	return (height - font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5 + font.get_ascent(font_size)


## Builds a themed label. [param shadow] adds a soft drop shadow for text that
## sits directly over the scene (HUD, tutorial) and needs to stay readable.
static func label(text: String, font: Font, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, shadow: bool = false, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 18))
		l.add_theme_constant_override("shadow_outline_size", maxi(2, size / 9))
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Pal.with_alpha(Pal.DEEP_NAVY, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	return l


## Styles a text field to match the card buttons: navy well, soft lavender rim
## that turns amber on focus, cream text and a muted placeholder. The box is
## drawn 6 px inside the control, like SoftButton's body, so fields and buttons
## of the same height line up in rows and columns.
static func field(e: LineEdit, size: int = 22, min_height: float = 61.0) -> LineEdit:
	e.add_theme_font_override("font", ui_medium())
	e.add_theme_font_size_override("font_size", size)
	e.custom_minimum_size.y = min_height
	e.add_theme_color_override("font_color", Pal.CREAM)
	e.add_theme_color_override("font_placeholder_color", Pal.with_alpha(Pal.LAVENDER.lerp(Pal.CREAM, 0.3), 0.75))
	e.add_theme_color_override("caret_color", Pal.AMBER)
	e.add_theme_color_override("selection_color", Pal.with_alpha(Pal.AMBER, 0.35))
	for state in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Pal.with_alpha(Pal.DEEP_NAVY, 0.82)
		box.border_color = Pal.with_alpha(Pal.AMBER, 0.85) if state == "focus" else Pal.with_alpha(Pal.LAVENDER, 0.55)
		box.set_border_width_all(2)
		box.set_corner_radius_all(int(min_height * 0.5 - 6.0))
		box.set_expand_margin_all(-6.0)
		box.content_margin_left = 24
		box.content_margin_right = 24
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		box.anti_aliasing = true
		e.add_theme_stylebox_override(state, box)
	return e
