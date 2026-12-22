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
}
const SCARVES := {
	"dusk": {"cost": 0, "colors": [Color("c4765a"), Color("9a5741"), Color("f4c77d")]},
	"indigo": {"cost": 32, "colors": [Color("747aab"), Color("484871"), Color("bfb4db")]},
	"midnight": {"cost": 55, "colors": [Color("27335c"), Color("161d38"), Color("f4c77d")]},
	"crimson": {"cost": 70, "colors": [Color("b53b4a"), Color("78212e"), Color("f5c095")]},
	"emerald": {"cost": 85, "colors": [Color("2e7d6c"), Color("1c4f46"), Color("a8e0cc")]},
	"aurora": {"cost": 110, "colors": [Color("7e5ea8"), Color("4a346e"), Color("f5b9d2")]},
	"gold": {"cost": 140, "colors": [Color("d9a441"), Color("8f631e"), Color("fff0b8")]},
}
const TRAILS := {
	"none": {"cost": 0, "colors": [Color("f4e9d7"), Color("f4c77d")]},
	"ember": {"cost": 40, "colors": [Color("f4c77d"), Color("c4765a")]},
	"stardust": {"cost": 75, "colors": [Color("fff3d7"), Color("747aab")]},
	"sakura": {"cost": 95, "colors": [Color("f5b9d2"), Color("d97a96")]},
	"golden": {"cost": 150, "colors": [Color("ffd97d"), Color("f4a261")]},
}


static func entries(group: String) -> Dictionary:
	match group:
		"city": return CITIES
		"cat": return CATS
		"scarf": return SCARVES
		"trail": return TRAILS
	return {}


static func price(group: String, item: String) -> int:
	return int(entries(group).get(item, {}).get("cost", -1))


static func dress_roof(source: RooftopDef, city: String) -> RooftopDef:
	if city == "sarajevo" or not CITIES.has(city):
		return source
	var profile: Dictionary = CITIES[city]
	var copy := source.duplicate() as RooftopDef
	copy.roof_color = source.roof_color.lerp(profile.roof, 0.76)
	copy.roof_color_alt = source.roof_color_alt.lerp(profile.roof.darkened(0.18), 0.7)
	copy.wall_color = source.wall_color.lerp(profile.wall, 0.52)
	copy.city_detail = city
	return copy
