class_name JourneyArt
extends RefCounted
## Shared painted pieces for the Journey pages: the player's own cat (the
## same painted pose frames the game uses) and the paper and ink colours of
## the travel notebook.

const PAPER := Color("efe4cf")
const PAPER_SHADE := Color("e2d3b8")
const PAPER_EDGE := Color("cdb995")
const INK := Color("2c2a3a")
const INK_SOFT := Color("5d5568")
const INK_RED := Color("a8523c")
const INK_BLUE := Color("3d4f7a")
const PENCIL := Color("9b8f80")

static var _textures: Dictionary = {}


## A painted pose ("idle", "perfect", ...) or "portrait" of a collection cat.
static func cat_pose(cat_id: String, pose: String = "idle") -> Texture2D:
	var entry: Dictionary = CatArt.CATS.get(cat_id, CatArt.CATS.get("black", {}))
	var frames: Dictionary = entry.get("frames", {})
	var frame: Dictionary = frames.get(pose, frames.get("portrait", {}))
	var path := str(frame.get("path", ""))
	if path == "":
		return null
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D
	return _textures[path]


## Hand-ruled notebook paper with a soft edge shadow.
static func paper(ci: CanvasItem, rect: Rect2, ruled: bool = true) -> void:
	UiDraw.soft_shadow(ci, rect.grow(-4.0), 6, Pal.with_alpha(Pal.DEEP_NAVY, 0.6), 16.0, 3)
	UiDraw.round_rect(ci, rect, 6, PAPER)
	UiDraw.round_rect(ci, rect.grow(-1.0), 6, Color(0, 0, 0, 0), Pal.with_alpha(PAPER_EDGE, 0.8), 2)
	if ruled:
		var y := rect.position.y + 64.0
		while y < rect.end.y - 18.0:
			ci.draw_line(Vector2(rect.position.x + 22.0, y), Vector2(rect.end.x - 22.0, y), Pal.with_alpha(INK_BLUE, 0.07), 1.0)
			y += 38.0


## A strip of washi tape holding something to the page.
static func tape(ci: CanvasItem, center: Vector2, length: float, angle: float, col: Color = Color(0.86, 0.72, 0.55, 0.72)) -> void:
	var d := Vector2.from_angle(angle)
	var n := d.orthogonal()
	var hw := 13.0
	var pts := PackedVector2Array()
	var a := center - d * length * 0.5
	var b := center + d * length * 0.5
	for k in 5:
		pts.append(a + n * lerpf(-hw, hw, float(k) / 4.0) + d * (2.5 if k % 2 == 0 else -1.5))
	for k in 5:
		pts.append(b + n * lerpf(hw, -hw, float(k) / 4.0) + d * (-2.5 if k % 2 == 0 else 1.5))
	ci.draw_colored_polygon(pts, col)


## A round inked passport stamp: double ring, curved city line, a centre
## motif and an optional date bar; slightly rotated and faded like real ink.
static func round_stamp(ci: CanvasItem, c: Vector2, r: float, ink: Color, top_text: String, center_text: String, angle: float, alpha: float = 1.0) -> void:
	var col := Pal.with_alpha(ink, ink.a * alpha)
	ci.draw_set_transform(c, angle, Vector2.ONE)
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, col, 3.0, true)
	ci.draw_arc(Vector2.ZERO, r - 7.0, 0.0, TAU, 56, col, 1.5, true)
	var font := Typo.with_spacing(Typo.ui_semibold(), 1.5)
	var fs := int(clampf(r * 0.2, 10.0, 15.0))
	# Text set along the top arc, one glyph at a time; long names get a
	# smaller size so they never wrap past the stamp's shoulders.
	var arc_r := r - 15.0
	var total := 0.0
	for attempt in 4:
		total = 0.0
		for ch in top_text:
			total += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if total / arc_r <= PI * 1.05 or fs <= 9:
			break
		fs -= 2
	var ang := -PI * 0.5 - (total / arc_r) * 0.5
	for ch in top_text:
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var mid := ang + (cw * 0.5) / arc_r
		var p := Vector2.from_angle(mid) * arc_r
		ci.draw_set_transform(c + p.rotated(angle), angle + mid + PI * 0.5, Vector2.ONE)
		ci.draw_string(font, Vector2(-cw * 0.5, fs * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		ang += cw / arc_r
	ci.draw_set_transform(c, angle, Vector2.ONE)
	var big := Typo.display(700.0, 72.0, 30.0, 0.0)
	var bs := int(r * 0.62)
	var tw := big.get_string_size(center_text, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x
	ci.draw_string(big, Vector2(-tw * 0.5, bs * 0.36), center_text, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, col)
	ci.draw_line(Vector2(-r * 0.55, r * 0.42), Vector2(r * 0.55, r * 0.42), col, 1.5, true)
	ci.draw_set_transform(Vector2.ZERO)


## A dashed pencil circle: a stop not reached yet.
static func pencil_ring(ci: CanvasItem, c: Vector2, r: float) -> void:
	var dashes := 22
	for k in dashes:
		var a0 := TAU * float(k) / float(dashes)
		ci.draw_arc(c, r, a0, a0 + TAU / float(dashes) * 0.55, 4, Pal.with_alpha(PENCIL, 0.75), 1.5, true)
