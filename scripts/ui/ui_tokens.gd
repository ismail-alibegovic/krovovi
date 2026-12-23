class_name UiTokens
extends RefCounted
## Unified KROVOVI design system tokens: colour semantics, city atlas themes,
## spacing scale, radii, motion timings, and reduced-motion helpers.

# --- Core editorial twilight palette -----------------------------------------
const BG_MIDNIGHT := Color("101827")
const SURFACE_TWILIGHT := Color("1C2A3E")
const SURFACE_ELEVATED := Color("24354B")
const SURFACE_DEEP := Color("0D1422")
const INK_IVORY := Color("F4EBDD")
const INK_SECONDARY := Color("C4CEDB")
const INK_MUTED := Color("8C99AD")
const ACCENT_SUNSET := Color("F2C27A")
const ACCENT_TERRACOTTA := Color("BC7860")
const ACCENT_SAGE := Color("85998F")

# --- Semantic states ---------------------------------------------------------
const STATE_SUCCESS := Color("7EB894")
const STATE_DANGER := Color("D97365")
const STATE_LOCKED_BG := Color("162030")
const STATE_LOCKED_INK := Color("7D8A9E")
const BORDER_SUBTLE := Color(0.957, 0.922, 0.867, 0.14)
const BORDER_MEDIUM := Color(0.957, 0.922, 0.867, 0.24)
const BORDER_ACCENT := Color(0.949, 0.761, 0.478, 0.45)

# --- Spacing & radius scale (logical 720x1280 design units) ------------------
const SP_XS := 4.0
const SP_SM := 8.0
const SP_MD := 16.0
const SP_LG := 24.0
const SP_XL := 32.0
const SP_2XL := 48.0

const RAD_SM := 12
const RAD_MD := 18
const RAD_LG := 24
const RAD_CARD := 30
const RAD_SHEET := 32

# --- Motion timings (seconds) ------------------------------------------------
const DUR_PRESS := 0.11
const DUR_SMALL := 0.20
const DUR_SCREEN := 0.30
const DUR_REWARD := 0.65

# --- Distinct city atlas palettes (Sarajevo, Istanbul, Paris) ----------------
const CITY_THEMES := {
	"sarajevo": {
		"paper": Color("141E30"),
		"paper_top": Color("1C2940"),
		"paper_bot": Color("101826"),
		"land": Color("1D2D3E"),
		"hill": Color("243942"),
		"hill_far": Color("1C2E39"),
		"water": Color("1B384A"),
		"water_edge": Color("85998F"),
		"roof": Color("BC7860"),
		"roof_dark": Color("8A4E3C"),
		"accent": Color("F2C27A"),
		"ink": Color("A9B8C2"),
		"sheet": Color("1A263B"),
	},
	"istanbul": {
		"paper": Color("102430"),
		"paper_top": Color("1B3242"),
		"paper_bot": Color("0E1C28"),
		"land": Color("1B333F"),
		"hill": Color("2A374C"),
		"hill_far": Color("373A54"),
		"water": Color("134152"),
		"water_edge": Color("5C949E"),
		"roof": Color("C87B56"),
		"roof_dark": Color("8D513A"),
		"accent": Color("F0C484"),
		"ink": Color("9FBCC4"),
		"sheet": Color("152B39"),
	},
	"paris": {
		"paper": Color("1B1E30"),
		"paper_top": Color("292842"),
		"paper_bot": Color("141726"),
		"land": Color("262A3E"),
		"hill": Color("38324B"),
		"hill_far": Color("463A56"),
		"water": Color("273652"),
		"water_edge": Color("A996B5"),
		"roof": Color("6E7591"),
		"roof_dark": Color("4B5169"),
		"accent": Color("EFCFA0"),
		"rose": Color("C88A97"),
		"ink": Color("B5AFC9"),
		"sheet": Color("212438"),
	},
}


static func city_theme(city_id: String) -> Dictionary:
	return CITY_THEMES.get(city_id, CITY_THEMES["sarajevo"])


static func reduced_motion() -> bool:
	if Save != null and Save.has_method("get_value"):
		return bool(Save.get_value("reduced_motion"))
	return false


static func motion_scale() -> float:
	return 0.0 if reduced_motion() else 1.0


## Draws a smooth vertex-coloured radial gradient fan with zero triangulation
## overhead or concentric banding, optionally clipped at [param clip_y].
static func draw_radial_fan(item: CanvasItem, center: Vector2, radius: float, inner_col: Color, outer_col: Color, clip_y: float = 1e9, segs: int = 44) -> void:
	if radius <= 0.5 or segs < 3 or item == null:
		return
	var pts := PackedVector2Array([Vector2(center.x, minf(center.y, clip_y))])
	var cols := PackedColorArray([inner_col])
	var indices := PackedInt32Array()
	for i in segs:
		var ang := TAU * float(i) / float(segs)
		var p := center + Vector2.from_angle(ang) * radius
		if p.y > clip_y:
			p.y = clip_y
		pts.append(p)
		cols.append(outer_col)
	for i in segs:
		var next_i := (i + 1) % segs
		indices.append(0)
		indices.append(1 + i)
		indices.append(1 + next_i)
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, pts, cols)
