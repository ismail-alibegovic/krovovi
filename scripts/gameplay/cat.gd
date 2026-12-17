class_name Cat
extends Node2D
## The original KROVOVI black cat, drawn entirely in code.
##
## The cat is a tiny procedural rig: a body blob, four curved legs, a head with
## big amber eyes, expressive ears and a terracotta scarf. Gameplay code moves
## and rotates the node; the cat itself handles pose blending, blinking, tail
## and scarf motion for each state:
##   RESTING, IDLE, CHARGING, FULL, TAKEOFF, AIRBORNE, LANDING, PERFECT,
##   TEETER, FALLING, CELEBRATE

enum State { RESTING, IDLE, CHARGING, FULL, TAKEOFF, AIRBORNE, LANDING, PERFECT, TEETER, FALLING, CELEBRATE }

const ART_SCALE := 0.96

# Palette of the cat (derived from the global palette anchors).
var fur := Color("24242D")
var fur_dark := Color("1A1A22")
var fur_light := Color("32323E")
var fur_hi := Color("4A4B60")
var scarf := Color("C4765A")
var scarf_dark := Color("9A5741")
var scarf_light := Color("F4C77D")
var _coat := "black"
## Wardrobe item drawing style: scarf, collar, bandana, bow, beret, flower.
var _wear := "scarf"

func set_costume(cat_id: String, scarf_id: String) -> void:
	_coat = cat_id if CollectionCatalog.CATS.has(cat_id) else "black"
	var colors: Array = CollectionCatalog.CATS[_coat]["colors"]
	fur = colors[0]
	fur_dark = colors[1]
	fur_light = colors[2]
	fur_hi = colors[3]
	var item: Dictionary = CollectionCatalog.SCARVES.get(scarf_id, CollectionCatalog.SCARVES["dusk"])
	_wear = str(item.get("kind", "scarf"))
	var fabric: Array = item["colors"]
	scarf = fabric[0]
	scarf_dark = fabric[1]
	scarf_light = fabric[2]
	_art = CatArt.CATS.get(_coat, {})
	queue_redraw()


# ---------------------------------------------------------------------------
# Painted sprite cats
# ---------------------------------------------------------------------------
## Idle height of every painted coat in world pixels: one scale convention
## for all cats. Collision and physics never look at the art.
const SPRITE_HEIGHT := 100.0
var _art: Dictionary = {}
static var _sprite_textures: Dictionary = {}
var _vy := 0.0
var _last_y := 0.0


static func _sprite_texture(path: String) -> Texture2D:
	if not _sprite_textures.has(path):
		_sprite_textures[path] = load(path)
	return _sprite_textures[path]


func has_painted_art() -> bool:
	return not _art.is_empty()


## The painted key pose for the current state.
func sprite_pose() -> String:
	match state:
		State.CHARGING, State.FULL:
			return "charge" if _charge > 0.12 else "idle"
		State.TAKEOFF:
			return "takeoff"
		State.AIRBORNE:
			return "airborne" if _vy < 0.0 else "descend"
		State.LANDING:
			return "land" if state_time < 0.22 else "idle"
		State.TEETER:
			return "land"
		State.FALLING:
			return "fall"
		State.PERFECT, State.CELEBRATE:
			return "perfect"
	return "idle"


func _draw_sprite() -> void:
	var frames: Dictionary = _art.frames
	var posed: bool = _art.posed
	var pose := sprite_pose()
	var f: Dictionary = frames[pose] if posed else frames.portrait
	var idle: Dictionary = frames.idle if posed else frames.portrait
	var s := SPRITE_HEIGHT / float(idle.height)
	var idle_foot: Vector2 = idle.foot
	var idle_center: Vector2 = idle.center
	var foot: Vector2 = f.foot
	var center: Vector2 = f.center
	var grounded := not posed or pose in ["idle", "charge", "land", "perfect"]
	var anchor := Vector2(center.x + idle_foot.x - idle_center.x, foot.y) if grounded else center + idle_foot - idle_center
	# Squash, stretch and lean on top of the key poses. Pivot: the paws.
	var sq := Vector2.ONE
	var rot := 0.0
	var c := clampf(_charge, 0.0, 1.0)
	var shake := Vector2.ZERO
	match state:
		State.RESTING, State.IDLE:
			sq.y = 1.0 + 0.012 * sin(_t * 2.4)
		State.CHARGING, State.FULL:
			# The crouch stays a readable measure of charge.
			var deep := 0.2 if not posed else 0.13
			sq = Vector2(1.0 + 0.05 * c, 1.0 - deep * c)
			var fr := clampf((c - 0.7) / 0.3, 0.0, 1.0)
			shake = Vector2(sin(_t * 64.0), cos(_t * 57.0) * 0.5) * fr * 1.4
		State.TAKEOFF:
			sq = Vector2(0.96, 1.06)
			rot = -0.08 if not posed else 0.0
		State.AIRBORNE:
			if not posed:
				rot = -0.14 if _vy < 0.0 else 0.1
				sq = Vector2(1.06, 0.97)
		State.LANDING:
			sq = Vector2(1.0 + 0.08 * impact, 1.0 - 0.1 * impact)
		State.TEETER:
			rot = sin(_t * 15.0) * 0.14
		State.FALLING:
			rot = (0.0 if posed else 0.3) + sin(_t * 9.0) * 0.06
	var lift := _hop_offset()
	draw_set_transform(Vector2(shake.x * facing, -lift + shake.y), rot * facing, Vector2(facing * s * sq.x, s * sq.y))
	var tex := _sprite_texture(f.path)
	if tex != null:
		# Portraits keep a studio shadow under the paws: stop at the paw line.
		var h := minf(float(tex.get_height()), foot.y + 4.0) if not posed else float(tex.get_height())
		var src := Rect2(0, 0, tex.get_width(), h)
		draw_texture_rect_region(tex, Rect2(-anchor, src.size), src)
	var u := float(idle.height) / SPRITE_HEIGHT
	var neck: Vector2 = f.neck
	var crown: Vector2 = f.crown
	_draw_sprite_wear(neck - anchor, crown - anchor, u)
	draw_set_transform(Vector2.ZERO)


## Wardrobe on painted cats, in image pixels; [param u] is one world pixel.
func _draw_sprite_wear(neck: Vector2, crown: Vector2, u: float) -> void:
	match _wear:
		"scarf", "collar", "bandana", "bow":
			var w := 3.6 if _wear == "scarf" else (2.2 if _wear == "collar" else 2.8)
			var band := PackedVector2Array()
			for i in 9:
				var a := lerpf(-0.15, PI + 0.15, float(i) / 8.0)
				band.append(neck + Vector2(cos(a) * 9.0, sin(a) * 4.2 - 2.0) * u)
			draw_polyline(band, scarf_dark, (w + 1.2) * u, true)
			draw_polyline(band, scarf, w * u, true)
			match _wear:
				"scarf":
					# Two tails trailing back in the wind of the jump.
					var flutter := sin(_t * 9.0) * (1.0 + 2.5 * wind)
					for k in 2:
						var tail := PackedVector2Array()
						for i in 6:
							var t := float(i) / 5.0
							tail.append(neck + Vector2(-4.0 - t * (9.0 + 9.0 * wind) - k * 2.5, 2.0 + t * (8.0 - 4.0 * wind) + sin(t * 3.0 + _t * 8.0) * flutter * t) * u)
						draw_polyline(tail, scarf_dark if k == 0 else scarf, 3.0 * u, true)
					draw_line(neck + Vector2(-3, 1) * u, neck + Vector2(3, 3) * u, Pal.with_alpha(scarf_light, 0.8), 1.0 * u, true)
				"collar":
					var bell := neck + Vector2(1.0, 6.0) * u
					draw_circle(bell, 2.4 * u, scarf_light)
					draw_circle(bell + Vector2(-0.7, -0.7) * u, 0.8 * u, Pal.with_alpha(Pal.CREAM, 0.9))
				"bandana":
					draw_colored_polygon(PackedVector2Array([neck + Vector2(-6, 1) * u, neck + Vector2(6, 2) * u, neck + Vector2(0.5, 11) * u]), scarf)
					for d in [Vector2(-1, 4), Vector2(2, 6), Vector2(0, 8), Vector2(-3, 2.5)]:
						draw_circle(neck + d * u, 0.7 * u, Pal.with_alpha(scarf_light, 0.9))
				"bow":
					var k2 := neck + Vector2(0.5, 3.5) * u
					draw_colored_polygon(PackedVector2Array([k2, k2 + Vector2(-6, -3.5) * u, k2 + Vector2(-6, 3.5) * u]), scarf)
					draw_colored_polygon(PackedVector2Array([k2, k2 + Vector2(6, -3.5) * u, k2 + Vector2(6, 3.5) * u]), scarf)
					draw_circle(k2, 1.8 * u, scarf_dark)
		"beret":
			var cb := crown + Vector2(-4.0, 1.0) * u
			_ellipse(cb, 9.5 * u, 3.6 * u, scarf_dark, -0.2)
			_ellipse(cb + Vector2(0.4, -1.2) * u, 8.8 * u, 3.3 * u, scarf, -0.2)
			draw_line(cb + Vector2(1, -4) * u, cb + Vector2(2, -7) * u, scarf_dark, 1.4 * u, true)
		"flower":
			var fc := crown + Vector2(-7.0, 3.0) * u
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				draw_circle(fc + Vector2(cos(a), sin(a)) * 2.8 * u, 2.3 * u, scarf if i % 2 == 0 else scarf_dark.lerp(scarf, 0.5))
			draw_circle(fc, 1.7 * u, scarf_light)

const COL_NOSE := Color("E39C86")

var state: State = State.IDLE
var state_time: float = 0.0
## +1 faces right, -1 faces left. Gameplay sets this from the jump direction.
var facing: float = 1.0
var _charge: float = 0.0

# Pose parameters (current values, blended toward per-state targets).
var crouch := 0.06
var stretch := 0.0
var ears := 0.0
var loaf := 0.0
var happy := 0.0
var scared := 0.0
var wind := 0.0
var paw_up := 0.0
var squint := 0.0
var mouth := 0.0
var tail_up := 0.0
var impact := 0.0

var _t: float = 0.0
var _blink_t: float = 1.0
var _next_blink: float = 2.4
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 424242
	_next_blink = _rng.randf_range(1.6, 3.6)


func set_state(s: State) -> void:
	if s == state:
		return
	state = s
	state_time = 0.0
	if s == State.LANDING or s == State.PERFECT:
		impact = 1.0
	if s == State.AIRBORNE and _charge < 0.0:
		pass


func set_charge(ratio: float) -> void:
	_charge = clampf(ratio, 0.0, 1.0)
	if _charge >= 0.999 and state == State.CHARGING:
		state = State.FULL
		state_time = 0.0
	elif _charge < 0.999 and state == State.FULL:
		state = State.CHARGING


func is_happy() -> bool:
	return state == State.PERFECT or state == State.CELEBRATE


func _process(delta: float) -> void:
	_t += delta
	state_time += delta
	# Screen-space vertical speed picks the rising or descending key pose.
	if delta > 0.0:
		_vy = lerpf(_vy, (position.y - _last_y) / delta, 0.5)
	_last_y = position.y
	impact = maxf(0.0, impact - delta * 4.4)
	_update_blink(delta)
	_blend_pose(delta)
	queue_redraw()


func _update_blink(delta: float) -> void:
	_blink_t += delta
	if _blink_t > _next_blink:
		_blink_t = 0.0
		_next_blink = _blink_t + _rng.randf_range(2.2, 5.2)
	# Blink closes for ~0.14 s at the start of every cycle.
	# blink strength = 1 while closing/opening.


func _blink_amount() -> float:
	if state != State.IDLE and state != State.RESTING:
		return 0.0
	var k := _blink_t
	if k < 0.07:
		return k / 0.07
	if k < 0.1:
		return 1.0
	if k < 0.17:
		return 1.0 - (k - 0.1) / 0.07
	return 0.0


func _blend_pose(delta: float) -> void:
	var t := _targets()
	var c := _blend(crouch, t["crouch"], t["rate_crouch"], delta)
	if state == State.CHARGING or state == State.FULL:
		# Crouch follows the hold closely so the input feels direct.
		var want := 0.10 + 0.90 * pow(clampf(_charge, 0.0, 1.0), 0.82)
		c = _blend(crouch, want, 26.0, delta)
	crouch = c
	stretch = _blend(stretch, t["stretch"], t["rate_stretch"], delta)
	ears = _blend(ears, t["ears"], 16.0, delta)
	loaf = _blend(loaf, t["loaf"], 7.0, delta)
	happy = _blend(happy, t["happy"], 13.0, delta)
	scared = _blend(scared, t["scared"], 15.0, delta)
	wind = _blend(wind, t["wind"], 10.0, delta)
	paw_up = _blend(paw_up, t["paw_up"], 14.0, delta)
	squint = _blend(squint, t["squint"], 15.0, delta)
	mouth = _blend(mouth, t["mouth"], 15.0, delta)
	tail_up = _blend(tail_up, t["tail_up"], 11.0, delta)
	if state == State.IDLE or state == State.RESTING:
		# Life while waiting: an ear flick every few seconds, a tail lift now and then.
		var ph := fmod(_t, 4.7)
		if ph < 0.28:
			ears = maxf(ears, 0.55 * sin(ph / 0.28 * PI))
		var tail_ph := fmod(_t + 1.9, 7.3)
		if tail_ph < 0.9:
			tail_up = maxf(tail_up, 0.4 * sin(tail_ph / 0.9 * PI))


func _blend(current: float, target: float, rate: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-rate * delta))


func _targets() -> Dictionary:
	match state:
		State.RESTING:
			return {"crouch": 0.88, "rate_crouch": 7.0, "stretch": 0.0, "rate_stretch": 8.0, "ears": 0.06, "loaf": 1.0, "happy": 0.0, "scared": 0.0, "wind": 0.0, "paw_up": 0.0, "squint": 0.0, "mouth": 0.0, "tail_up": 0.0}
		State.IDLE:
			return {"crouch": 0.04, "rate_crouch": 12.0, "stretch": 0.0, "rate_stretch": 14.0, "ears": 0.0, "loaf": 0.0, "happy": 0.0, "scared": 0.0, "wind": 0.08, "paw_up": 0.0, "squint": 0.0, "mouth": 0.0, "tail_up": 0.0}
		State.CHARGING, State.FULL:
			var r := clampf(_charge, 0.0, 1.0)
			return {"crouch": 0.06 + 0.86 * r, "rate_crouch": 22.0, "stretch": 0.0, "rate_stretch": 22.0, "ears": 0.3 + 0.7 * r, "loaf": 0.0, "happy": 0.0, "scared": 0.08 * r, "wind": 0.2 + 0.4 * r, "paw_up": 0.0, "squint": 0.18 + 0.75 * r, "mouth": 0.0, "tail_up": 0.3 + 0.7 * r}
		State.TAKEOFF:
			return {"crouch": 0.0, "rate_crouch": 34.0, "stretch": 1.0, "rate_stretch": 28.0, "ears": 0.55, "loaf": 0.0, "happy": 0.0, "scared": 0.0, "wind": 0.85, "paw_up": 0.0, "squint": 0.15, "mouth": 0.2, "tail_up": 0.55}
		State.AIRBORNE:
			return {"crouch": 0.0, "rate_crouch": 16.0, "stretch": 0.48, "rate_stretch": 11.0, "ears": 0.62, "loaf": 0.0, "happy": 0.0, "scared": 0.3, "wind": 1.0, "paw_up": 0.0, "squint": 0.0, "mouth": 0.18, "tail_up": 0.25}
		State.LANDING:
			return {"crouch": 0.08, "rate_crouch": 15.0, "stretch": 0.0, "rate_stretch": 24.0, "ears": 0.12, "loaf": 0.0, "happy": 0.0, "scared": 0.0, "wind": 0.2, "paw_up": 0.0, "squint": 0.0, "mouth": 0.0, "tail_up": 0.45}
		State.PERFECT:
			return {"crouch": 0.05, "rate_crouch": 14.0, "stretch": 0.0, "rate_stretch": 20.0, "ears": 0.0, "loaf": 0.0, "happy": 1.0, "scared": 0.0, "wind": 0.25, "paw_up": 0.25, "squint": 0.0, "mouth": 0.55, "tail_up": 0.85}
		State.TEETER:
			return {"crouch": 0.16, "rate_crouch": 18.0, "stretch": 0.0, "rate_stretch": 20.0, "ears": 0.95, "loaf": 0.0, "happy": 0.0, "scared": 1.0, "wind": 0.5, "paw_up": 1.0, "squint": 0.0, "mouth": 0.95, "tail_up": 1.0}
		State.FALLING:
			return {"crouch": 0.0, "rate_crouch": 20.0, "stretch": 0.3, "rate_stretch": 16.0, "ears": 0.85, "loaf": 0.0, "happy": 0.0, "scared": 1.0, "wind": 1.0, "paw_up": 0.8, "squint": 0.0, "mouth": 1.0, "tail_up": 0.85}
		State.CELEBRATE:
			return {"crouch": 0.04, "rate_crouch": 14.0, "stretch": 0.45, "rate_stretch": 12.0, "ears": 0.0, "loaf": 0.0, "happy": 1.0, "scared": 0.0, "wind": 0.55, "paw_up": 1.0, "squint": 0.0, "mouth": 0.65, "tail_up": 0.9}
	return {}


func _hop_offset() -> float:
	match state:
		State.PERFECT:
			if state_time < 0.52:
				return 15.0 * sin(state_time / 0.52 * PI)
			return 0.0
		State.CELEBRATE:
			return 9.0 * absf(sin(_t * 5.4))
		State.RESTING:
			return sin(_t * 1.5) * 0.9
		State.IDLE:
			return sin(_t * 2.2) * 0.7
	return 0.0


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------
func _draw() -> void:
	if not _art.is_empty():
		_draw_sprite()
		return
	var lift := _hop_offset()
	var shake := Vector2.ZERO
	if state == State.CHARGING or state == State.FULL:
		var fr := clampf((_charge - 0.7) / 0.3, 0.0, 1.0)
		shake = Vector2(sin(_t * 64.0), cos(_t * 57.0) * 0.55) * fr * 1.5
	# Everything below is drawn facing right in local units; the transform flips
	# for left-facing jumps. Rotation / world position live on the node.
	draw_set_transform(Vector2(shake.x * facing, -lift + shake.y), 0.0, Vector2(facing * ART_SCALE, ART_SCALE))

	var c := clampf(crouch + impact * 0.72, 0.0, 1.0)
	var st := clampf(stretch, 0.0, 1.0)
	var air := clampf(st, 0.0, 1.0)
	var loaf_amt := clampf(loaf, 0.0, 1.0)

	# --- Rig -----------------------------------------------------------------
	var spine_y := lerpf(-35.0, -18.0, c)
	spine_y -= sin(_t * 1.7) * (0.8 if state == State.IDLE or state == State.RESTING else 0.0)
	var hip := Vector2(-18.0, spine_y)
	var sho := Vector2(11.0 + 1.5 * c, spine_y - 1.0 + 1.5 * c)
	var squash := lerpf(1.0, 0.7, c)
	var rump_rx := (18.5 + 2.0 * loaf_amt) * (1.0 + 0.05 * c - 0.05 * st)
	var rump_ry := 17.5 * squash * (1.0 - 0.04 * st) + 1.5 * loaf_amt
	var chest_rx := (17.0 + 1.0 * loaf_amt) * (1.0 - 0.06 * st)
	var chest_ry := 16.5 * squash * (1.0 - 0.08 * st) + 1.0 * loaf_amt

	var head_off := Vector2(17.0, lerpf(-15.5, -8.5, c) - loaf_amt * 6.0 - 2.0 * happy)
	head_off += Vector2(0.0, sin(_t * 2.1) * 0.6)
	var head := sho + head_off
	var head_r := 15.5

	# --- Scarf ribbon (behind everything) -------------------------------------
	if _wear == "scarf":
		_draw_ribbon(head)

	# --- Tail ----------------------------------------------------------------
	_draw_tail(hip, sho, c, air)

	# --- Legs ----------------------------------------------------------------
	var wave := sin(_t * 17.0)
	var wave2 := sin(_t * 15.0 + 1.4)
	var front_ground := Vector2(sho.x + 5.0, 0.0)
	var back_ground := Vector2(hip.x - 2.0, 0.0)
	var front_air := sho + Vector2(17.0 + 2.0 * sin(_t * 8.0), 12.5 + 2.0 * cos(_t * 8.0))
	var back_air := hip + Vector2(-19.0 - 2.0 * sin(_t * 8.0), 15.5 - 2.0 * cos(_t * 8.0))
	var front_paw := front_ground.lerp(front_air, air)
	var back_paw := back_ground.lerp(back_air, air)
	# Raised, waving front paws for balance / panic / celebration.
	if paw_up > 0.001:
		var raised := sho + Vector2(17.0 + 5.0 * wave, -1.0 + 9.0 * wave2)
		front_paw = front_paw.lerp(raised, paw_up)

	var front_top := sho + Vector2(3.0, 7.0)
	var back_top := hip + Vector2(-5.0, 7.0)

	if loaf_amt < 0.35:
		var leg_alpha := 1.0 - smoothstep(0.0, 0.35, loaf_amt)
		# Far legs (behind body, slightly ahead and darker).
		var far_col := Pal.with_alpha(fur_dark, leg_alpha)
		_draw_leg(back_top + Vector2(6.0, -1.0), back_paw + Vector2(5.5, -2.0), Vector2(-3.0 - 5.0 * c, 1.0), 6.6, far_col)
		_draw_leg(front_top + Vector2(5.0, -1.0), front_paw + Vector2(4.5, -2.0), Vector2(2.0 + 3.0 * c, 0.5), 6.4, far_col)

	# --- Body ----------------------------------------------------------------
	_draw_body(hip, sho, rump_rx, rump_ry, chest_rx, chest_ry, c, st)

	if loaf_amt < 0.35:
		var leg_alpha2 := 1.0 - smoothstep(0.0, 0.35, loaf_amt)
		# Near legs.
		var near_col := Pal.with_alpha(fur, leg_alpha2)
		_draw_leg(back_top, back_paw, Vector2(-4.5 - 7.0 * c - 3.0 * air, 1.5), 7.4, near_col)
		_draw_leg(front_top, front_paw, Vector2(3.0 + 5.0 * c + 2.0 * air, 1.0), 7.0, near_col)
		if _coat == "tuxedo":
			# White socks.
			_ellipse(back_paw + Vector2(1.6, -0.6), 5.0, 3.4, Pal.with_alpha(fur_light, leg_alpha2))
			_ellipse(front_paw + Vector2(1.6, -0.6), 4.8, 3.3, Pal.with_alpha(fur_light, leg_alpha2))
	else:
		# Tucked front paws peeking out of the loaf.
		_ellipse(Vector2(sho.x + 9.0, -3.2), 7.5, 4.0, fur)
		_ellipse(Vector2(hip.x + 8.0, -3.0), 7.5, 3.8, fur_dark)

	# --- Neck wear -----------------------------------------------------------
	_draw_neck_wear(head)

	# --- Ears and head -------------------------------------------------------
	_draw_ear(head, Vector2(1.0, -13.0), Vector2(11.5, -9.5), Vector2(6.5, -29.5), 1.0, true)
	_ellipse(head, head_r, head_r * 0.94, fur, 0.0, 30)
	if _coat == "siamese":
		_ellipse(head + Vector2(5, 2), head_r * 0.76, head_r * 0.72, fur_dark)
	elif _coat == "tabby":
		for i in 3:
			var x := -5.0 + 5.0 * i
			draw_line(head + Vector2(x, -head_r * 0.80), head + Vector2(x + 1.8, -head_r * 0.42), fur_dark, 2.1, true)
	elif _coat == "calico":
		_ellipse(head + Vector2(-5, -3), head_r * 0.57, head_r * 0.63, fur_light)
		_ellipse(head + Vector2(8, -5), head_r * 0.29, head_r * 0.47, fur_dark)
	elif _coat == "tuxedo":
		# White blaze down the face.
		draw_colored_polygon(PackedVector2Array([head + Vector2(6.5, -6.0), head + Vector2(11.5, -4.0), head + Vector2(15.0, 9.0), head + Vector2(3.0, 10.0)]), fur_light)
	elif _coat == "spotted":
		for p in [Vector2(-6, -9), Vector2(-1, -11), Vector2(-9, -3)]:
			draw_circle(head + p, 1.9, fur_dark)
	# Soft top rim light on the head.
	draw_arc(head, head_r - 0.9, deg_to_rad(196.0), deg_to_rad(272.0), 12, Pal.with_alpha(fur_hi, 0.95), 2.4, true)
	# Cheek fluff.
	_fluff(head + Vector2(-13.0, 1.0), head + Vector2(-22.0, 6.0), head + Vector2(-11.5, 8.0))
	_fluff(head + Vector2(-11.0, 8.0), head + Vector2(-18.0, 13.5), head + Vector2(-7.0, 13.0))
	# Near ear on top of the head.
	_draw_ear(head, Vector2(-12.5, -6.5), Vector2(-1.5, -12.5), Vector2(-15.0, -28.0), 1.0, false)

	# --- Face ----------------------------------------------------------------
	_draw_face(head)
	_draw_head_wear(head)


# ---------------------------------------------------------------------------
# Body parts
# ---------------------------------------------------------------------------
func _ellipse(center: Vector2, rx: float, ry: float, col: Color, rot: float = 0.0, segments: int = 24) -> void:
	var pts := PackedVector2Array()
	var cr := cos(rot)
	var sr := sin(rot)
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var x := cos(a) * rx
		var y := sin(a) * ry
		pts.append(center + Vector2(x * cr - y * sr, x * sr + y * cr))
	draw_colored_polygon(pts, col)


func _blob_circle(center: Vector2, r: float) -> void:
	if r > 0.4:
		draw_circle(center, r, fur)


func _fluff(a: Vector2, tip: Vector2, b: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([a, tip, b]), fur)


func _draw_body(hip: Vector2, sho: Vector2, rump_rx: float, rump_ry: float, chest_rx: float, chest_ry: float, c: float, st: float) -> void:
	var steps := 15
	var arch := sin(clampf(c, 0.0, 1.0) * PI) * 2.5
	var top_pts := PackedVector2Array()
	for i in steps:
		var t := float(i) / float(steps - 1)
		var s := smoothstep(0.0, 1.0, t)
		var p := hip.lerp(sho, t)
		p.y -= sin(t * PI) * (1.2 + arch)
		var rx := lerpf(rump_rx, chest_rx, s)
		var ry := lerpf(rump_ry, chest_ry, s)
		_ellipse(p, rx, ry, fur, 0.0, 22)
		if i >= 2 and i <= steps - 3:
			top_pts.append(p + Vector2(0.0, -ry + 2.2))
	# Fur highlights: a cool top rim and a warmer chest patch.
	if top_pts.size() >= 2:
		draw_polyline(top_pts, Pal.with_alpha(fur_hi, 0.7), 2.2, true)
	var chest := sho + Vector2(4.0, 4.0)
	_ellipse(chest, chest_rx * 0.46, chest_ry * 0.6, Pal.with_alpha(fur_light, 0.85))
	_ellipse(hip + Vector2(2.0, 5.0), rump_rx * 0.52, rump_ry * 0.34, Pal.with_alpha(fur_light, 0.5))
	# Tiny tufts along the back for a hand-drawn silhouette.
	var mid := hip.lerp(sho, 0.5)
	var tuft := Pal.mix(fur, fur_light, 0.3)
	_fluff_col(mid + Vector2(-3.0, -lerpf(rump_ry, chest_ry, 0.5) + 1.5), mid + Vector2(-7.0, -lerpf(rump_ry, chest_ry, 0.5) - 4.0), mid + Vector2(1.0, -lerpf(rump_ry, chest_ry, 0.5) + 2.5), tuft)
	_draw_coat_pattern(hip, sho, rump_rx, rump_ry, chest_rx, chest_ry)
	if st > 0.75:
		# Speed stretch: a faint motion highlight along the back.
		draw_polyline(PackedVector2Array([hip + Vector2(-4.0, -rump_ry + 3.0), mid + Vector2(0.0, -rump_ry + 2.0), sho + Vector2(2.0, -chest_ry + 3.0)]), Pal.with_alpha(Pal.CREAM, 0.25 * (st - 0.75) * 4.0), 3.0, true)


func _fluff_col(a: Vector2, tip: Vector2, b: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, tip, b]), col)


func _draw_leg(top: Vector2, paw: Vector2, control: Vector2, width: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var t := float(i) / float(steps)
		var q := top.lerp(control, t).lerp(control.lerp(paw, t), t)
		pts.append(q)
	# Taper: thick at the top, slimmer at the ankle.
	for i in pts.size():
		var r := lerpf(width * 0.5, width * 0.34, float(i) / float(steps - 1 if steps > 1 else 1))
		draw_circle(pts[i], r, col)
	# Little paw.
	_ellipse(paw + Vector2(1.6, -0.6), width * 0.62, width * 0.42, col, 0.0, 14)


func _draw_tail(hip: Vector2, sho: Vector2, c: float, air: float) -> void:
	var root := hip + Vector2(-15.0, -2.5)
	var sway := sin(_t * 1.7) * 5.0
	var sway2 := sin(_t * 2.3 + 1.1) * 5.0
	var ph := _t * 9.0
	var quiver := 0.0
	if state == State.FULL or state == State.CHARGING:
		quiver = clampf((_charge - 0.65) / 0.35, 0.0, 1.0) * 2.4
	# Relaxed question-mark tail.
	var r1 := root + Vector2(-13.0, -5.0 + sway * 0.3)
	var r2 := root + Vector2(-19.0 + sway * 0.7, -29.0)
	var r3 := root + Vector2(-5.0 + sway, -40.0 - sway2 * 0.4)
	# Upright, alert tail.
	var u1 := root + Vector2(-8.0, -14.0)
	var u2 := root + Vector2(-9.0 + sway * 0.5, -42.0)
	var u3 := root + Vector2(4.0 + sway * 0.8, -55.0 - sway2 * 0.5)
	# Streaming tail in the air.
	var s1 := root + Vector2(-20.0, 1.0 + sin(ph) * 4.0)
	var s2 := root + Vector2(-40.0, 4.0 + sin(ph + 1.2) * 7.0)
	var s3 := root + Vector2(-58.0, 3.0 + sin(ph + 2.2) * 10.0)
	# Loaf: tail curled around the paws to the front.
	var l1 := root + Vector2(-7.0, 9.0)
	var l2 := Vector2(hip.x + 5.0, -4.0)
	var l3 := Vector2(sho.x + 10.0 + sin(_t * 1.4) * 2.5, -3.4)

	var p0 := root
	var p1 := r1.lerp(u1, tail_up).lerp(s1, air).lerp(l1, loaf)
	var p2 := r2.lerp(u2, tail_up).lerp(s2, air).lerp(l2, loaf)
	var p3 := r3.lerp(u3, tail_up).lerp(s3, air).lerp(l3, loaf)
	if quiver > 0.0:
		var q := Vector2(sin(_t * 47.0), cos(_t * 41.0)) * quiver
		p2 += q
		p3 += q * 1.6

	var samples := _catmull([p0, p1, p2, p3], 18)
	var col := fur.lerp(fur_light, 0.2)
	for i in samples.size():
		var t := float(i) / float(samples.size() - 1)
		var r := lerpf(7.6, 5.2, pow(t, 0.8))
		draw_circle(samples[i], r, col)
	# A soft highlight on the upper side of the tail root.
	draw_circle(samples[3] + Vector2(-1.0, -2.6), 2.2, Pal.with_alpha(fur_hi, 0.6))
	# Coloured tail tips and rings.
	match _coat:
		"tuxedo":
			for i in range(samples.size() - 5, samples.size()):
				draw_circle(samples[i], 5.0, fur_light)
		"sand", "siamese":
			for i in range(samples.size() - 8, samples.size()):
				draw_circle(samples[i], 5.3, fur_dark)
		"tabby", "spotted":
			for i in range(6, samples.size(), 9):
				draw_circle(samples[i], 5.6, Pal.with_alpha(fur_dark, 0.85))


func _catmull(pts: Array, per_seg: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := pts.size()
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for j in per_seg:
			var t := float(j) / float(per_seg)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[n - 1])
	return out


func _draw_ribbon(head: Vector2) -> void:
	var neck := head + Vector2(-11.0, 8.0)
	var w := clampf(wind, 0.0, 1.0)
	var t := _t
	var hang1 := neck + Vector2(-3.0, 11.0)
	var hang2 := neck + Vector2(-5.0 + sin(t * 1.6) * 2.0, 25.0)
	var hang3 := neck + Vector2(-1.0 + sin(t * 1.9) * 3.5, 37.0)
	var str1 := neck + Vector2(-19.0, 3.0 + sin(t * 13.0) * 4.0 * w)
	var str2 := neck + Vector2(-36.0, 6.0 + sin(t * 13.0 + 1.3) * 8.0)
	var str3 := neck + Vector2(-50.0, 8.0 + sin(t * 13.0 + 2.4) * 12.0)
	var p0 := neck
	var p1 := hang1.lerp(str1, w)
	var p2 := hang2.lerp(str2, w)
	var p3 := hang3.lerp(str3, w)
	if state == State.CHARGING or state == State.FULL:
		var q := Vector2(sin(_t * 38.0), cos(_t * 33.0)) * clampf((_charge - 0.6) / 0.4, 0.0, 1.0) * 1.6
		p2 += q
		p3 += q * 2.0
	var samples := _catmull([p0, p1, p2, p3], 12)
	for i in samples.size():
		var k := float(i) / float(samples.size() - 1)
		var r := lerpf(6.2, 3.8, k)
		var col := scarf.lerp(scarf_dark, k * 0.55)
		if k > 0.8:
			col = Pal.mix(scarf, scarf_light, 0.45)
		draw_circle(samples[i], r, col)
	# A folded inner edge for depth.
	for i in samples.size():
		var k := float(i) / float(samples.size() - 1)
		if i % 2 == 0:
			draw_circle(samples[i] + Vector2(0.0, lerpf(1.8, 1.0, k)), lerpf(2.2, 1.4, k), Pal.with_alpha(scarf_dark, 0.55))


func _draw_scarf_band(head: Vector2) -> void:
	# Wrapped around the neck between head and shoulders.
	var a := head + Vector2(-11.5, 9.0)
	var b := head + Vector2(2.0, 14.5)
	var ctrl := head + Vector2(-3.0, 15.5)
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	for i in pts.size():
		draw_circle(pts[i], lerpf(5.6, 4.6, float(i) / 8.0), scarf)
	# Trim stripe and knot.
	for i in range(2, 8):
		draw_circle(pts[i] + Vector2(0.0, -2.6), 1.25, Pal.with_alpha(scarf_light, 0.7))
	draw_circle(a + Vector2(-1.0, 1.0), 6.2, scarf_dark)
	draw_circle(a + Vector2(-1.0, 0.2), 4.6, scarf)


func _draw_ear(head: Vector2, base_a: Vector2, base_b: Vector2, tip_off: Vector2, size_mul: float, far: bool) -> void:
	var back := clampf(ears, 0.0, 1.0)
	var a := head + base_a
	var b := head + base_b
	var tip := head + tip_off + Vector2(-9.0, 12.0) * back
	var outer := fur if not far and _coat != "siamese" else fur_dark
	# Rounded triangle: two quadratic sides with slightly convex bases.
	var pts := PackedVector2Array()
	var n := 6
	# side a -> tip (bulging outward to the left)
	var ctrl1 := a.lerp(tip, 0.5) + Vector2(-3.2, 1.0)
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(a.lerp(ctrl1, t).lerp(ctrl1.lerp(tip, t), t))
	# side tip -> b (almost straight, slight bulge right)
	var ctrl2 := tip.lerp(b, 0.5) + Vector2(1.8, 0.6)
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		pts.append(tip.lerp(ctrl2, t).lerp(ctrl2.lerp(b, t), t))
	# base b -> a slightly curved down
	var ctrl3 := (a + b) * 0.5 + Vector2(0.0, 3.2)
	for i in range(1, 5):
		var t := float(i) / 5.0
		pts.append(b.lerp(ctrl3, t).lerp(ctrl3.lerp(a, t), t))
	draw_colored_polygon(pts, outer)
	# Inner ear: scaled toward the tip.
	var center := (a + b + tip) / 3.0
	var ia := a.lerp(center, 0.34)
	var ib := b.lerp(center, 0.34)
	var itip := tip.lerp(center, 0.2) + Vector2(-0.6, 1.4)
	var inner_col := Pal.mix(COL_NOSE, Pal.TERRACOTTA, 0.35)
	if far:
		inner_col = Pal.mix(inner_col, fur_dark, 0.3)
	draw_colored_polygon(PackedVector2Array([ia, itip, ib]), Pal.with_alpha(inner_col, 0.92))
	var _unused := size_mul


func _draw_face(head: Vector2) -> void:
	var head_r := 15.5
	var blink := _blink_amount()
	var happy_amt := clampf(happy, 0.0, 1.0)
	var scared_amt := clampf(scared, 0.0, 1.0)
	var eye_open := clampf(1.0 - squint * 0.42, 0.0, 1.0)
	if scared_amt > 0.0:
		eye_open = maxf(eye_open, scared_amt * 1.08)
	var wide := 1.0 + 0.22 * scared_amt
	var rim := Pal.mix(fur_hi, Pal.AMBER, 0.35 + 0.35 * squint)
	# Subtle amber glow behind the eyes while charging.
	if squint > 0.4:
		draw_circle(head + Vector2(6.0, -1.5), 15.0, Pal.with_alpha(Pal.AMBER, 0.08 * squint))
	# Muzzle patch, nose and mouth.
	var muzzle := head + Vector2(9.6, 5.4)
	_ellipse(muzzle, 7.4, 5.4, Pal.mix(fur, fur_light, 0.7), 0.0, 18)
	_ellipse(muzzle + Vector2(0.4, 1.2), 4.6, 2.6, Pal.with_alpha(fur_hi, 0.42), 0.0, 14)
	# Nose: small rounded triangle.
	var nose_c := head + Vector2(10.4, 3.2)
	draw_colored_polygon(PackedVector2Array([
		nose_c + Vector2(-2.5, -1.3), nose_c + Vector2(2.5, -1.3), nose_c + Vector2(0.2, 1.9)]), COL_NOSE)
	draw_circle(nose_c + Vector2(-1.4, -0.2), 0.9, Pal.with_alpha(Pal.CREAM, 0.5))
	var m_open := clampf(mouth, 0.0, 1.0)
	if m_open > 0.25:
		_ellipse(nose_c + Vector2(0.0, 5.4), 2.6 + 0.6 * m_open, 1.2 + 2.4 * m_open * 0.7, Pal.mix(Pal.DEEP_NAVY, Pal.TERRACOTTA, 0.25), 0.0, 14)
		_ellipse(nose_c + Vector2(0.0, 7.2 + 1.6 * m_open), 1.8, 1.0 + 0.5 * m_open, COL_NOSE, 0.0, 12)
	else:
		var mouth_col := Pal.with_alpha(Pal.CREAM, 0.55)
		draw_polyline(PackedVector2Array([nose_c + Vector2(0.0, 1.8), nose_c + Vector2(-2.2, 3.9), nose_c + Vector2(-4.4, 3.2)]), mouth_col, 1.4, true)
		draw_polyline(PackedVector2Array([nose_c + Vector2(0.0, 1.8), nose_c + Vector2(2.2, 3.9), nose_c + Vector2(4.4, 3.2)]), mouth_col, 1.4, true)

	# Whiskers.
	var wcol := Pal.with_alpha(Pal.CREAM, 0.55)
	draw_polyline(PackedVector2Array([head + Vector2(14.0, 5.0), head + Vector2(24.0, 2.6), head + Vector2(32.0, 2.2)]), wcol, 1.3, true)
	draw_polyline(PackedVector2Array([head + Vector2(14.6, 6.8), head + Vector2(25.0, 6.6), head + Vector2(33.0, 7.4)]), wcol, 1.3, true)
	draw_polyline(PackedVector2Array([head + Vector2(13.6, 8.4), head + Vector2(22.0, 10.4), head + Vector2(29.0, 13.2)]), wcol, 1.3, true)
	draw_polyline(PackedVector2Array([head + Vector2(4.0, 6.0), head + Vector2(-3.0, 4.6), head + Vector2(-8.0, 5.0)]), Pal.with_alpha(Pal.CREAM, 0.35), 1.2, true)
	draw_polyline(PackedVector2Array([head + Vector2(4.0, 8.0), head + Vector2(-3.0, 9.4), head + Vector2(-8.5, 11.0)]), Pal.with_alpha(Pal.CREAM, 0.35), 1.2, true)

	# Eyes.
	var eyes: Array[Vector2] = [head + Vector2(1.4, -2.2), head + Vector2(10.4, -1.6)]
	for idx in eyes.size():
		var ec := eyes[idx]
		var is_far_eye := idx == 0
		var scale_mul := 0.94 if is_far_eye else 1.0
		if happy_amt > 0.5:
			# Joyful closed eyes: upward arcs.
			var r := 5.2 * scale_mul
			draw_polyline(PackedVector2Array([ec + Vector2(-r, 1.6), ec + Vector2(-r * 0.45, -1.8), ec + Vector2(0.0, -3.0), ec + Vector2(r * 0.45, -1.8), ec + Vector2(r, 1.6)]), Pal.CREAM, 2.6, true)
			draw_circle(ec + Vector2(r + 1.2, -3.8), 1.2, Pal.with_alpha(Pal.AMBER, 0.9))
			continue
		if blink > 0.55:
			# Contented blink: gentle downward arcs.
			var r2 := 5.0 * scale_mul
			draw_polyline(PackedVector2Array([ec + Vector2(-r2, -0.8), ec + Vector2(-r2 * 0.5, 1.6), ec + Vector2(0.0, 2.4), ec + Vector2(r2 * 0.5, 1.6), ec + Vector2(r2, -0.8)]), Pal.CREAM, 2.4, true)
			continue
		var rx := 4.5 * wide * scale_mul
		var ry := 5.2 * eye_open * (0.96 + 0.22 * happy_amt) * scale_mul
		if ry < 0.9:
			ry = 0.9
		# Eye socket rim, iris, pupil, highlight.
		_ellipse(ec, rx + 1.0, ry + 1.0, Pal.mix(fur_dark, Pal.CHARCOAL, 0.5), 0.0, 18)
		_ellipse(ec, rx, ry, Pal.AMBER, 0.0, 20)
		_ellipse(ec + Vector2(0.3, ry * 0.22), rx * 0.82, ry * 0.66, Pal.mix(Pal.AMBER, Pal.CREAM, 0.42), 0.0, 18)
		var pupil_rx := (1.55 - 0.55 * scared_amt) * scale_mul
		var pupil_ry := (3.7 - 1.3 * scared_amt) * minf(eye_open, 1.0) * (0.96 + 0.2 * happy_amt) * scale_mul
		_ellipse(ec + Vector2(0.2, 0.2), maxf(pupil_rx, 0.7), maxf(pupil_ry, 1.0), Pal.DEEP_NAVY, 0.0, 16)
		draw_circle(ec + Vector2(-rx * 0.34, -ry * 0.38), 1.35 * scale_mul, Pal.with_alpha(Pal.CREAM, 0.95))
		draw_circle(ec + Vector2(rx * 0.32, ry * 0.36), 0.7 * scale_mul, Pal.with_alpha(Pal.CREAM, 0.6))

	# Soft rim highlight near the brow.
	draw_arc(head + Vector2(1.0, -2.0), head_r - 2.4, deg_to_rad(205.0), deg_to_rad(250.0), 8, Pal.with_alpha(rim, 0.75), 2.0, true)



# ---------------------------------------------------------------------------
# Coats and wardrobe
# ---------------------------------------------------------------------------
func _draw_coat_pattern(hip: Vector2, sho: Vector2, rump_rx: float, rump_ry: float, chest_rx: float, chest_ry: float) -> void:
	match _coat:
		"tuxedo":
			_ellipse(sho + Vector2(7.0, 6.0), chest_rx * 0.52, chest_ry * 0.66, fur_light)
		"tabby":
			for i in 4:
				var p := hip.lerp(sho, 0.15 + 0.22 * float(i))
				var ry := lerpf(rump_ry, chest_ry, 0.2 * float(i))
				draw_line(p + Vector2(-1.0, -ry + 1.5), p + Vector2(2.5, -ry * 0.35), Pal.with_alpha(fur_dark, 0.8), 3.0, true)
		"spotted":
			var spots := [Vector2(0.1, -0.55), Vector2(0.3, -0.2), Vector2(0.45, -0.62), Vector2(0.62, -0.3), Vector2(0.8, -0.58), Vector2(0.22, -0.82), Vector2(0.55, -0.85)]
			for k in spots.size():
				var sp: Vector2 = spots[k]
				var p2 := hip.lerp(sho, sp.x)
				var ry2 := lerpf(rump_ry, chest_ry, sp.x)
				draw_circle(p2 + Vector2(0, ry2 * sp.y), 2.6 - 0.25 * float(k % 3), Pal.with_alpha(fur_dark, 0.85))
		"sand":
			var back := PackedVector2Array()
			for i in 8:
				var t := float(i) / 7.0
				back.append(hip.lerp(sho, t) + Vector2(0.0, -lerpf(rump_ry, chest_ry, t) + 2.6))
			draw_polyline(back, Pal.with_alpha(fur_dark, 0.55), 3.0, true)
		"smoke":
			_ellipse(hip.lerp(sho, 0.5) + Vector2(0, 4.0), (rump_rx + chest_rx) * 0.4, (rump_ry + chest_ry) * 0.2, Pal.with_alpha(fur_light, 0.35))


func _draw_neck_wear(head: Vector2) -> void:
	match _wear:
		"scarf":
			_draw_scarf_band(head)
		"collar":
			_draw_thin_band(head, 3.2)
			var bell := head + Vector2(-3.5, 17.5)
			draw_circle(bell, 4.4, scarf_light)
			draw_circle(bell + Vector2(-1.3, -1.3), 1.4, Pal.with_alpha(Pal.CREAM, 0.8))
			draw_line(bell + Vector2(-2.6, 1.6), bell + Vector2(2.6, 1.6), Pal.with_alpha(Pal.CHARCOAL, 0.6), 1.2, true)
		"bandana":
			_draw_thin_band(head, 3.6)
			var a := head + Vector2(-11.0, 10.0)
			var b := head + Vector2(3.0, 15.0)
			var tip := head + Vector2(-6.0 + sin(_t * 2.0) * 0.8 - 6.0 * clampf(wind, 0.0, 1.0), 27.0)
			draw_colored_polygon(PackedVector2Array([a, b, tip]), scarf)
			for d in [Vector2(-5, 15), Vector2(-2, 20), Vector2(-7, 21), Vector2(-1, 14)]:
				draw_circle(head + d, 1.2, Pal.with_alpha(scarf_light, 0.9))
		"bow":
			_draw_thin_band(head, 2.6)
			var k := head + Vector2(-3.0, 15.5)
			draw_colored_polygon(PackedVector2Array([k, k + Vector2(-8.5, -5.0), k + Vector2(-8.5, 5.0)]), scarf)
			draw_colored_polygon(PackedVector2Array([k, k + Vector2(8.5, -5.0), k + Vector2(8.5, 5.0)]), scarf)
			draw_circle(k, 2.6, scarf_dark)
		_:
			pass


func _draw_thin_band(head: Vector2, width: float) -> void:
	var a := head + Vector2(-11.5, 9.5)
	var b := head + Vector2(2.0, 14.5)
	var ctrl := head + Vector2(-3.0, 15.5)
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	draw_polyline(pts, scarf_dark, width + 1.4, true)
	draw_polyline(pts, scarf, width, true)


func _draw_head_wear(head: Vector2) -> void:
	match _wear:
		"beret":
			var c := head + Vector2(-4.0, -13.0)
			_ellipse(c, 13.5, 5.6, scarf_dark, -0.18)
			_ellipse(c + Vector2(0.5, -1.6), 12.5, 5.2, scarf, -0.18)
			_ellipse(c + Vector2(-3.0, -3.0), 5.0, 1.8, Pal.with_alpha(scarf_light, 0.45), -0.18)
			draw_line(c + Vector2(1.0, -5.5), c + Vector2(2.5, -9.5), scarf_dark, 2.0, true)
		"flower":
			var f := head + Vector2(-9.0, -15.0)
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				draw_circle(f + Vector2(cos(a), sin(a)) * 3.8, 3.2, scarf if i % 2 == 0 else scarf_dark.lerp(scarf, 0.5))
			draw_circle(f, 2.4, scarf_light)
