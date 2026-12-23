class_name V2Step
extends RefCounted
## One step in a KROVOVI 2.0 level.
##
## Supports:
##  - Standard cardinal rooftop placement (reusing RooftopDef & elevation)
##  - Diamond fork-and-converge branching (Safe default roof + Risk/Shortcut roof
##    on the orthogonal axis, converging cleanly on the next step with pure
##    cardinal jumps and zero overlaps)
##  - Optional precision collectible charm (placed at an intentional offset on
##    the primary roof or on the Risk branch roof)
##  - Interactive bazaar lantern (ignited when landing on the designated roof)

var rooftop_id: String = "terracotta_wide"
var direction: Vector2i = Vector2i(1, 0)
var gap: float = 0.0
var elevation: float = 0.0
var facade: int = Rooftop.SarajevoFacade.MAHALA

## Optional diamond branch offered when jumping INTO this step from step i - 1.
## When true, step i has a Safe roof (primary) and an orthogonal Risk/Shortcut roof (alt).
## Step i + 1 automatically converges at P + (dx_primary, dy_alt) so BOTH branches
## reach step i + 1 via pure cardinal jumps!
var has_branch: bool = false
var alt_rooftop_id: String = "terracotta_small"
var alt_gap: float = 1.8
var alt_elevation: float = 0.45
var alt_facade: int = Rooftop.SarajevoFacade.DOKSAT
var primary_label_key: String = "v2.branch.safe_btn"
var alt_label_key: String = "v2.branch.risk_btn"

## Optional collectible charm on this step.
var has_collectible: bool = false
## Offset in ground units relative to the roof's landing_center (for precision placement).
var collectible_offset: Vector2 = Vector2.ZERO
## If true (and has_branch), the collectible sits on the Risk/Shortcut branch roof.
var collectible_on_alt: bool = false
## Optional: requires active Roof Flow (tier >= 3) to awaken a radiant bonus charm?
## False means always collectible by landing near it.
var collectible_flow_bonus: bool = false

## Optional interactive bazaar lantern on this step (ignites on landing).
var has_lantern: bool = false
var lantern_on_alt: bool = false
var lantern_color: Color = Color("ffb85c")


static func make(
	p_roof: String,
	p_dir: Vector2i = Vector2i(1, 0),
	p_gap: float = 1.2,
	p_elev: float = 0.0,
	p_facade: int = Rooftop.SarajevoFacade.MAHALA
) -> V2Step:
	var s := V2Step.new()
	s.rooftop_id = p_roof
	s.direction = p_dir
	s.gap = p_gap
	s.elevation = p_elev
	s.facade = p_facade
	return s


func with_branch(
	p_alt_roof: String,
	p_alt_gap: float,
	p_alt_elev: float = 0.45,
	p_alt_facade: int = Rooftop.SarajevoFacade.DOKSAT,
	p_primary_label_key: String = "v2.branch.safe_btn",
	p_alt_label_key: String = "v2.branch.risk_btn"
) -> V2Step:
	has_branch = true
	alt_rooftop_id = p_alt_roof
	alt_gap = p_alt_gap
	alt_elevation = p_alt_elev
	alt_facade = p_alt_facade
	primary_label_key = p_primary_label_key
	alt_label_key = p_alt_label_key
	return self


func with_collectible(p_offset: Vector2 = Vector2.ZERO, p_on_alt: bool = false, p_flow_bonus: bool = false) -> V2Step:
	has_collectible = true
	collectible_offset = p_offset
	collectible_on_alt = p_on_alt
	collectible_flow_bonus = p_flow_bonus
	return self


func with_lantern(p_on_alt: bool = false, p_color: Color = Color("ffb85c")) -> V2Step:
	has_lantern = true
	lantern_on_alt = p_on_alt
	lantern_color = p_color
	return self


## Orthogonal cardinal direction used for the Risk/Shortcut branch.
func alt_direction() -> Vector2i:
	return Vector2i(direction.y, direction.x)
