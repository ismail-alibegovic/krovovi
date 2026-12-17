class_name CityStyle
extends RefCounted
## Art direction for the three cities: palettes, roof materials and eight
## building archetypes each. Pure data. Nothing here is read by jump physics,
## landing evaluation, course generation or ranked replay: an archetype only
## changes how a rooftop's facade, roof material and chimneys are painted.
##
## Archetype keys (all optional except name/wall):
##   wall, wall2, trim, shade  colours of the main plaster/timber/stone
##   texture   plaster | clapboard | half_timber | brick | stone | banded | ashlar
##   crown     eave_tile | mansard | timber_eave | cornice | parapet
##   window    rect | arched | lattice | french | shutter | bifora | horseshoe
##   floors    real storeys above the ground floor (the rest becomes plinth)
##   plinth    stone | rustic | brick (fills a hill house down to the street)
##   ground    shop | arcade | cafe | door | carriage | rustic
##   balcony   none | iron_line | iron | timber | glazed
##   bay       none | cumba | doksat   (projecting upper bay on the south wall)
##   ornament  none | pediment | quoins | secession | stripes
##   roof      terracotta | alaturka | zinc | slate | lead (top surface material)
##   chimney   sarajevo | istanbul | paris

const CITIES := ["sarajevo", "istanbul", "paris"]

## Atmosphere presets for the whole scene. Purely visual.
const ATMOSPHERES := ["dusk", "night", "rain", "snow"]

const PALETTES := {
	"sarajevo": {
		"sky_top": Color("131c33"), "sky_mid": Color("3a3f63"), "sky_low": Color("c98a73"), "sun": Color("f6c27a"),
		"haze": Color("2b3050"), "street": Color("161b2c"), "lamp": Color("ffcf86"),
		"hill_far": Color("5b5675"), "hill_near": Color("2e3150"), "ink": Color("1c2238"),
	},
	"istanbul": {
		"sky_top": Color("16193a"), "sky_mid": Color("4b3f6e"), "sky_low": Color("e19a72"), "sun": Color("ffb36b"),
		"haze": Color("302c55"), "street": Color("17182c"), "lamp": Color("ffd08a"),
		"hill_far": Color("4f4a72"), "hill_near": Color("2c2a4c"), "ink": Color("1d1d3a"),
		"water": Color("2f4566"), "water_hi": Color("e7a77a"),
	},
	"paris": {
		"sky_top": Color("111a30"), "sky_mid": Color("37486e"), "sky_low": Color("b49aa8"), "sun": Color("f3d4a0"),
		"haze": Color("2a3654"), "street": Color("141a2a"), "lamp": Color("ffe0a2"),
		"hill_far": Color("4d5a7c"), "hill_near": Color("27304b"), "ink": Color("1a2135"),
	},
}

const ROOFS := {
	"terracotta": [Color("b8653f"), Color("94503a")],
	"alaturka": [Color("c47a4f"), Color("9f5c3c")],
	"zinc": [Color("8d99a8"), Color("6c7889")],
	"slate": [Color("5d6779"), Color("4a5263")],
	"lead": [Color("98a0a8"), Color("7b838d")],
}

const ARCHETYPES := {
	"sarajevo": [
		{"name": "mahala_house", "wall": Color("e7dac4"), "wall2": Color("5b3d2e"), "trim": Color("4c3226"), "texture": "half_timber",
			"crown": "eave_tile", "window": "lattice", "floors": 2, "plinth": "stone", "ground": "door", "balcony": "none",
			"bay": "doksat", "ornament": "none", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "austro_block", "wall": Color("d9a75e"), "wall2": Color("e8cf9c"), "trim": Color("f1e3c4"), "texture": "plaster",
			"crown": "cornice", "window": "rect", "floors": 5, "plinth": "rustic", "ground": "shop", "balcony": "iron",
			"bay": "none", "ornament": "pediment", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "secession", "wall": Color("c9a7a0"), "wall2": Color("e9d6c8"), "trim": Color("f4e8d8"), "texture": "plaster",
			"crown": "cornice", "window": "arched", "floors": 5, "plinth": "rustic", "ground": "cafe", "balcony": "iron",
			"bay": "none", "ornament": "secession", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "carsija_row", "wall": Color("dccdb6"), "wall2": Color("6e4a33"), "trim": Color("553626"), "texture": "plaster",
			"crown": "eave_tile", "window": "shutter", "floors": 1, "plinth": "stone", "ground": "shop", "balcony": "timber",
			"bay": "none", "ornament": "none", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "stone_han", "wall": Color("b3a690"), "wall2": Color("8e826f"), "trim": Color("d9ccb3"), "texture": "stone",
			"crown": "eave_tile", "window": "arched", "floors": 2, "plinth": "stone", "ground": "arcade", "balcony": "none",
			"bay": "none", "ornament": "none", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "moorish_hall", "wall": Color("d6a26a"), "wall2": Color("a8493a"), "trim": Color("f2dcb4"), "texture": "banded",
			"crown": "parapet", "window": "horseshoe", "floors": 4, "plinth": "rustic", "ground": "arcade", "balcony": "none",
			"bay": "none", "ornament": "stripes", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "brick_townhouse", "wall": Color("a65d45"), "wall2": Color("e3d2b8"), "trim": Color("e9dcc4"), "texture": "brick",
			"crown": "eave_tile", "window": "shutter", "floors": 3, "plinth": "stone", "ground": "door", "balcony": "timber",
			"bay": "none", "ornament": "quoins", "roof": "terracotta", "chimney": "sarajevo"},
		{"name": "clock_kula", "wall": Color("c4b69c"), "wall2": Color("978a74"), "trim": Color("e6d9be"), "texture": "stone",
			"crown": "timber_eave", "window": "arched", "floors": 4, "plinth": "stone", "ground": "rustic", "balcony": "none",
			"bay": "none", "ornament": "quoins", "roof": "terracotta", "chimney": "sarajevo"},
	],
	"istanbul": [
		{"name": "timber_konak", "wall": Color("8e3b32"), "wall2": Color("6a2b25"), "trim": Color("e9dcc4"), "texture": "clapboard",
			"crown": "timber_eave", "window": "shutter", "floors": 3, "plinth": "stone", "ground": "door", "balcony": "none",
			"bay": "cumba", "ornament": "none", "roof": "alaturka", "chimney": "istanbul"},
		{"name": "ochre_cumba", "wall": Color("cf9f58"), "wall2": Color("a87a3e"), "trim": Color("f2e6cc"), "texture": "clapboard",
			"crown": "timber_eave", "window": "lattice", "floors": 3, "plinth": "stone", "ground": "shop", "balcony": "none",
			"bay": "cumba", "ornament": "none", "roof": "alaturka", "chimney": "istanbul"},
		{"name": "galata_stone", "wall": Color("aba59b"), "wall2": Color("8a847b"), "trim": Color("d8d1c3"), "texture": "ashlar",
			"crown": "cornice", "window": "arched", "floors": 5, "plinth": "rustic", "ground": "arcade", "balcony": "iron",
			"bay": "none", "ornament": "quoins", "roof": "lead", "chimney": "istanbul"},
		{"name": "pera_nouveau", "wall": Color("e4cdb6"), "wall2": Color("c9a893"), "trim": Color("f6ebdc"), "texture": "plaster",
			"crown": "cornice", "window": "bifora", "floors": 5, "plinth": "rustic", "ground": "cafe", "balcony": "iron",
			"bay": "cumba", "ornament": "secession", "roof": "alaturka", "chimney": "istanbul"},
		{"name": "pastel_yali", "wall": Color("d9a79b"), "wall2": Color("b78378"), "trim": Color("f3e8dc"), "texture": "clapboard",
			"crown": "timber_eave", "window": "shutter", "floors": 2, "plinth": "stone", "ground": "door", "balcony": "timber",
			"bay": "none", "ornament": "none", "roof": "alaturka", "chimney": "istanbul"},
		{"name": "terrace_house", "wall": Color("e8ddcb"), "wall2": Color("4f7f86"), "trim": Color("4f7f86"), "texture": "plaster",
			"crown": "parapet", "window": "rect", "floors": 4, "plinth": "rustic", "ground": "shop", "balcony": "glazed",
			"bay": "none", "ornament": "none", "roof": "lead", "chimney": "istanbul"},
		{"name": "banded_han", "wall": Color("c9b49a"), "wall2": Color("a35b45"), "trim": Color("e7dccb"), "texture": "banded",
			"crown": "parapet", "window": "arched", "floors": 3, "plinth": "stone", "ground": "arcade", "balcony": "none",
			"bay": "none", "ornament": "stripes", "roof": "lead", "chimney": "istanbul"},
		{"name": "mint_rowhouse", "wall": Color("9db8a2"), "wall2": Color("7a9883"), "trim": Color("eef0e2"), "texture": "clapboard",
			"crown": "timber_eave", "window": "shutter", "floors": 4, "plinth": "brick", "ground": "shop", "balcony": "glazed",
			"bay": "cumba", "ornament": "none", "roof": "alaturka", "chimney": "istanbul"},
	],
	"paris": [
		{"name": "haussmann", "wall": Color("ddd0b5"), "wall2": Color("c6b597"), "trim": Color("efe6d2"), "texture": "ashlar",
			"crown": "mansard", "window": "french", "floors": 5, "plinth": "rustic", "ground": "shop", "balcony": "iron_line",
			"bay": "none", "ornament": "pediment", "roof": "zinc", "chimney": "paris"},
		{"name": "haussmann_corner", "wall": Color("e2d6bd"), "wall2": Color("cbbb9e"), "trim": Color("f3ead8"), "texture": "ashlar",
			"crown": "mansard", "window": "french", "floors": 5, "plinth": "rustic", "ground": "cafe", "balcony": "iron_line",
			"bay": "none", "ornament": "quoins", "roof": "zinc", "chimney": "paris"},
		{"name": "faubourg", "wall": Color("d4c2a6"), "wall2": Color("6f8296"), "trim": Color("ece1cc"), "texture": "plaster",
			"crown": "mansard", "window": "shutter", "floors": 4, "plinth": "rustic", "ground": "door", "balcony": "iron",
			"bay": "none", "ornament": "none", "roof": "slate", "chimney": "paris"},
		{"name": "art_nouveau", "wall": Color("cdbb99"), "wall2": Color("8c9a7d"), "trim": Color("efe3c8"), "texture": "ashlar",
			"crown": "mansard", "window": "arched", "floors": 5, "plinth": "rustic", "ground": "cafe", "balcony": "iron",
			"bay": "doksat", "ornament": "secession", "roof": "zinc", "chimney": "paris"},
		{"name": "brick_vosges", "wall": Color("a8584a"), "wall2": Color("e3d6bd"), "trim": Color("e6dac2"), "texture": "brick",
			"crown": "mansard", "window": "rect", "floors": 3, "plinth": "rustic", "ground": "arcade", "balcony": "none",
			"bay": "none", "ornament": "quoins", "roof": "slate", "chimney": "paris"},
		{"name": "atelier", "wall": Color("d8cdb9"), "wall2": Color("3c4658"), "trim": Color("eee5d4"), "texture": "plaster",
			"crown": "cornice", "window": "rect", "floors": 4, "plinth": "rustic", "ground": "carriage", "balcony": "iron",
			"bay": "none", "ornament": "none", "roof": "zinc", "chimney": "paris"},
		{"name": "cafe_corner", "wall": Color("e6dcc8"), "wall2": Color("8f2f35"), "trim": Color("f6efe0"), "texture": "plaster",
			"crown": "mansard", "window": "french", "floors": 4, "plinth": "rustic", "ground": "cafe", "balcony": "iron",
			"bay": "none", "ornament": "none", "roof": "zinc", "chimney": "paris"},
		{"name": "marais_house", "wall": Color("d9c7a5"), "wall2": Color("7a5a43"), "trim": Color("eadfc6"), "texture": "half_timber",
			"crown": "eave_tile", "window": "rect", "floors": 3, "plinth": "stone", "ground": "carriage", "balcony": "none",
			"bay": "none", "ornament": "none", "roof": "slate", "chimney": "paris"},
	],
}

## The archetype that suits a tall tower roof, per city.
const TOWER_ARCHETYPE := {"sarajevo": 7, "istanbul": 2, "paris": 5}


static func archetype_count(city: String) -> int:
	return ARCHETYPES.get(city, ARCHETYPES.sarajevo).size()


static func palette(city: String) -> Dictionary:
	return PALETTES.get(city, PALETTES.sarajevo)


static func archetype(city: String, index: int) -> Dictionary:
	var list: Array = ARCHETYPES.get(city, ARCHETYPES.sarajevo)
	return list[posmod(index, list.size())]


## Deterministic, purely visual choice of a building family for a placed roof.
## Neighbouring steps never share an archetype; tall towers get the city's
## tower family. [param step] is the roof's step index on its route.
static func pick(city: String, def: RooftopDef, step: int) -> int:
	if def != null and def.style == RooftopDef.Style.TOWER:
		return int(TOWER_ARCHETYPE.get(city, 7))
	var seed := (def.decor_seed if def != null else 0) * 7 + step * 3
	var n := archetype_count(city)
	var index := posmod(seed, n)
	# Keep the tower family for towers so each family reads clearly.
	if index == int(TOWER_ARCHETYPE.get(city, 7)):
		index = posmod(index + 1, n)
	return index


static func roof_colors(material: String) -> Array:
	return ROOFS.get(material, ROOFS.terracotta)


static func lamp(city: String) -> Color:
	return palette(city).lamp
