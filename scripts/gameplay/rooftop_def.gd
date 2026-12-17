class_name RooftopDef
extends Resource
## Authoring definition for one rooftop design: size, landing surface and
## art directions. The runtime geometry is derived from this in RooftopGeometry.

enum Style { TERRACOTTA, TOWNHOUSE, FLAT_CHIMNEY, GARDEN, SKYLIGHT, TOWER }

@export var id: StringName = &"roof"
@export var display_name: String = "Roof"
@export var style: Style = Style.TERRACOTTA

@export_group("Dimensions (ground units)")
## Total visual top surface, along the ground u axis.
@export_range(1.0, 10.0, 0.05) var width: float = 4.0
## Total visual top surface, along the ground v axis.
@export_range(1.0, 10.0, 0.05) var depth: float = 4.0
## Height of the visible facade below the top surface (z units).
@export_range(0.5, 6.0, 0.05) var facade_depth: float = 2.4
## Strips along the far (-u / -v) edges reserved for decoration. They are
## visibly raised or furnished and are NOT part of the landing surface.
@export_range(0.0, 2.5, 0.05) var landing_inset_u: float = 0.0
@export_range(0.0, 2.5, 0.05) var landing_inset_v: float = 0.0

@export_group("Art")
@export var roof_color: Color = Color("B86C52")
@export var roof_color_alt: Color = Color("9E5B45")
@export var wall_color: Color = Color("8C6B5C")
@export var accent_color: Color = Color("F4C77D")
@export var decor_seed: int = 1
## Emits occasional chimney smoke puffs.
@export var has_smoke: bool = false
## Cosmetic façade treatment; never consulted by the route geometry.
var city_detail := ""
## Building family index inside [CityStyle] for [member city_detail]. Visual only.
var archetype := 0


## The full visual top surface in roof-local ground coordinates.
func top_rect_local() -> Rect2:
	return Rect2(-width * 0.5, -depth * 0.5, width, depth)


## The landable surface in roof-local ground coordinates. The far edges keep
## their decorative strips; the landing area always reaches the near edges.
func landing_rect_local() -> Rect2:
	var u0 := -width * 0.5 + landing_inset_u
	var v0 := -depth * 0.5 + landing_inset_v
	return Rect2(u0, v0, width * 0.5 - u0, depth * 0.5 - v0)


## Half extent of the visual top surface along a cardinal ground direction.
func half_extent(axis_dir: Vector2i) -> float:
	return width * 0.5 if absi(axis_dir.x) == 1 else depth * 0.5
