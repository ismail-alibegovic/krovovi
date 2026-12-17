class_name CollectionCatalog
extends RefCounted
## Content data only. No gameplay tuning belongs here.
const CITIES := {
	"sarajevo": {"cost": 0, "sky": Color("916b87"), "roof": Color("b86c52"), "wall": Color("ad8575"), "landmark": "sebilj"},
	"istanbul": {"cost": 160, "sky": Color("997485"), "roof": Color("ad6557"), "wall": Color("bb927a"), "landmark": "domes"},
	"paris": {"cost": 300, "sky": Color("6f759b"), "roof": Color("6c718e"), "wall": Color("bfab8d"), "landmark": "eiffel"},
}
const CATS := {
	"black": {"cost": 0, "colors": [Color("24242d"), Color("1a1a22"), Color("32323e"), Color("4a4b60")]},
	"orange": {"cost": 18, "colors": [Color("bc6f42"), Color("87452e"), Color("e4a775"), Color("f2c08b")]},
	"white": {"cost": 45, "colors": [Color("e6d7c1"), Color("a89a98"), Color("faebd1"), Color("fff3d7")]},
	"tabby": {"cost": 65, "colors": [Color("8e7974"), Color("493d44"), Color("bb9b89"), Color("c8a88d")]},
	"siamese": {"cost": 85, "colors": [Color("d1b395"), Color("54414b"), Color("ead0ad"), Color("f3d5ad")]},
	"calico": {"cost": 110, "colors": [Color("e7d3bd"), Color("473440"), Color("efaf78"), Color("f4dec0")]},
	"tuxedo": {"cost": 130, "colors": [Color("23232b"), Color("17171e"), Color("f1ead9"), Color("4a4b60")]},
	"smoke": {"cost": 150, "colors": [Color("6f7890"), Color("4c5368"), Color("aab1c4"), Color("c3c9d8")]},
	"sand": {"cost": 175, "colors": [Color("c9a26f"), Color("8a6440"), Color("ead2a8"), Color("f1dcb6")]},
	"spotted": {"cost": 200, "colors": [Color("d6b07a"), Color("4b3527"), Color("f0dcb8"), Color("f3e2c2")]},
}
## Wardrobe. The save group keeps its historical "scarf" id so existing
## saves, ownership and selections stay valid; "kind" decides the drawing.
const SCARVES := {
	"dusk": {"cost": 0, "kind": "scarf", "colors": [Color("c4765a"), Color("9a5741"), Color("f4c77d")]},
	"indigo": {"cost": 32, "kind": "scarf", "colors": [Color("747aab"), Color("484871"), Color("bfb4db")]},
	"sage": {"cost": 40, "kind": "scarf", "colors": [Color("7f9b7a"), Color("54705a"), Color("e3e6c4")]},
	"collar_bell": {"cost": 55, "kind": "collar", "colors": [Color("b2433f"), Color("7f2c2c"), Color("f2c46a")]},
	"flower": {"cost": 60, "kind": "flower", "colors": [Color("f4e9d7"), Color("e59aa2"), Color("f4c77d")]},
	"bandana": {"cost": 70, "kind": "bandana", "colors": [Color("3f6a9a"), Color("2b4a70"), Color("f4e9d7")]},
	"bowtie": {"cost": 80, "kind": "bow", "colors": [Color("d8a24a"), Color("a6762c"), Color("f6dc9c")]},
	"beret": {"cost": 95, "kind": "beret", "colors": [Color("8f2f3f"), Color("62202c"), Color("d77a86")]},
}


static func entries(group: String) -> Dictionary:
	match group:
		"city": return CITIES
		"cat": return CATS
		"scarf": return SCARVES
	return {}


static func price(group: String, item: String) -> int:
	return int(entries(group).get(item, {}).get("cost", -1))


## Terrace pavements keep their own stone, tinted toward each city.
const TERRACE_TONE := {"sarajevo": Color("c9b79e"), "istanbul": Color("c9a27e"), "paris": Color("b5ada0")}


## A visual copy of [param source] dressed as one of the city's building
## families. Collision geometry is never read from the copy: Game keeps the
## original definition in RooftopGeometry.
static func dress_roof(source: RooftopDef, city: String, step: int = 0) -> RooftopDef:
	if not CITIES.has(city):
		city = "sarajevo"
	var copy := source.duplicate() as RooftopDef
	var index := CityStyle.pick(city, source, step)
	var arch := CityStyle.archetype(city, index)
	if source.style == RooftopDef.Style.TERRACOTTA or source.style == RooftopDef.Style.TOWNHOUSE:
		var roof := CityStyle.roof_colors(str(arch.get("roof", "terracotta")))
		copy.roof_color = roof[0]
		copy.roof_color_alt = roof[1]
	elif city != "sarajevo":
		copy.roof_color = source.roof_color.lerp(TERRACE_TONE[city], 0.55)
		copy.roof_color_alt = source.roof_color_alt.lerp(TERRACE_TONE[city].darkened(0.2), 0.5)
	copy.wall_color = arch.get("wall", source.wall_color)
	copy.city_detail = city
	copy.archetype = index
	if source.style == RooftopDef.Style.TERRACOTTA or source.style == RooftopDef.Style.TOWNHOUSE:
		copy.has_smoke = step % 3 == 1
	return copy
