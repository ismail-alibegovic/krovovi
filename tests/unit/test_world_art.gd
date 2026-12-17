extends "res://tests/test_case.gd"
## M5.5 city architecture: content coverage and the visual-only guarantees.

const ALLOWED := {
	"texture": ["plaster", "clapboard", "half_timber", "brick", "stone", "banded", "ashlar"],
	"crown": ["eave_tile", "mansard", "timber_eave", "cornice", "parapet"],
	"window": ["rect", "arched", "lattice", "french", "shutter", "bifora", "horseshoe"],
	"ground": ["shop", "arcade", "cafe", "door", "carriage", "rustic"],
	"balcony": ["none", "iron_line", "iron", "timber", "glazed"],
	"bay": ["none", "cumba", "doksat"],
	"roof": ["terracotta", "alaturka", "zinc", "slate", "lead"],
}


func test_each_city_has_eight_distinct_archetypes() -> void:
	for city in CityStyle.CITIES:
		var list: Array = CityStyle.ARCHETYPES[city]
		check(list.size() >= 8, "%s has at least eight building families" % city)
		var names := {}
		var signatures := {}
		for arch: Dictionary in list:
			names[arch.name] = true
			signatures["%s|%s|%s|%s|%s" % [arch.texture, arch.crown, arch.window, arch.ground, arch.wall]] = true
			for key in ALLOWED:
				check(str(arch.get(key, "")) in ALLOWED[key], "%s.%s %s is known" % [city, arch.name, key])
		check_eq(names.size(), list.size(), city + " archetype names are unique")
		check_eq(signatures.size(), list.size(), city + " archetypes differ visually")


func test_cities_use_distinct_materials() -> void:
	var crowns := {}
	for city in CityStyle.CITIES:
		var counts := {}
		for arch: Dictionary in CityStyle.ARCHETYPES[city]:
			counts[arch.crown] = int(counts.get(arch.crown, 0)) + 1
		var top := ""
		var best := 0
		for k in counts:
			if counts[k] > best:
				best = counts[k]
				top = k
		crowns[city] = top
	check_ne(crowns.sarajevo, crowns.paris, "Sarajevo and Paris read differently at the roof line")
	check_eq(crowns.paris, "mansard", "Paris is a mansard city")
	check_eq(crowns.istanbul, "timber_eave", "Istanbul is a timber-eave city")


func test_dressing_never_changes_collision_geometry() -> void:
	var t := load(Game.TUNING_PATH) as JumpTuning
	for pool_def: RooftopDef in EndlessCourse.POOL:
		for city in CityStyle.CITIES:
			for step in 12:
				var dressed := CollectionCatalog.dress_roof(pool_def, city, step)
				check_eq(dressed.landing_rect_local(), pool_def.landing_rect_local())
				check_eq(dressed.top_rect_local(), pool_def.top_rect_local())
				check_eq(dressed.landing_inset_u, pool_def.landing_inset_u)
				check_eq(dressed.landing_inset_v, pool_def.landing_inset_v)
				check(dressed != pool_def, "dressing works on a copy")
	check(t != null, "tuning loads")


func test_neighbouring_steps_change_family() -> void:
	for city in CityStyle.CITIES:
		var def: RooftopDef = EndlessCourse.POOL[0]
		var seen := {}
		for step in 16:
			var a := CityStyle.pick(city, def, step)
			check_ne(a, CityStyle.pick(city, def, step + 1), "%s step %d repeats its neighbour" % [city, step])
			seen[a] = true
		check(seen.size() >= 6, city + " shows many families on one route")


func test_painter_order_rule() -> void:
	var g := Rect2(0, 0, 4, 4)
	check(CityBlock.behind_or_beside(Rect2(-3, 0, 2, 2), g), "-u neighbour is behind")
	check(CityBlock.behind_or_beside(Rect2(0, -3, 2, 2), g), "-v neighbour is behind")
	check(not CityBlock.behind_or_beside(Rect2(5, 0, 2, 2), g), "+u neighbour in the same column is in front")
	check(not CityBlock.behind_or_beside(Rect2(0, 5, 2, 2), g), "+v neighbour in the same column is in front")
	check(not CityBlock.behind_or_beside(Rect2(1, 1, 2, 2), g), "overlap rejected")
	check(CityBlock.behind_or_beside(Rect2(-4, 6, 2, 2), g), "screen-left neighbour does not share a column")


func _check_blocks(roofs: Array[RooftopGeometry], city: String) -> int:
	var made: Array[Rooftop] = []
	var count := 0
	for geometry in roofs:
		var roof := Rooftop.new()
		roof.setup(geometry)
		roof.def = CollectionCatalog.dress_roof(geometry.def, city, geometry.step_index)
		var block := CityBlock.new()
		roof.add_child(block)
		block.setup(roof, roofs)
		roof.block = block
		made.append(roof)
		for f in block.infill_footprints():
			count += 1
			for other in roofs:
				var o := CityBlock.footprint(other.center, other.def.width * 0.5, other.def.depth * 0.5)
				check(not f.intersects(o), "neighbour never overlaps a gameplay roof")
				check(CityBlock.behind_or_beside(f, o, 0.0), "neighbour never sits in front of a gameplay roof")
		for child in block.get_children():
			if child is CityBlock.InfillBuilding:
				check(child.top_z <= geometry.elevation - CityBlock.LOW_MARGIN + 0.0001, "neighbours stay clearly lower")
				check(child.z_index < 0 and not child.z_as_relative, "neighbours draw beneath every gameplay roof")
	for roof in made:
		roof.free()
	return count


func test_neighbours_respect_main_route() -> void:
	var route := RouteManager.new(load(Game.ROUTE_PATH) as RouteDef)
	for city in CityStyle.CITIES:
		check(_check_blocks(route.roofs, city) > 8, city + " main route gets neighbours")


func test_neighbours_respect_endless_route() -> void:
	var t := load(Game.TUNING_PATH) as JumpTuning
	var course := EndlessCourse.new(20261217)
	var roofs: Array[RooftopGeometry] = [course.first()]
	for i in 40:
		roofs.append(course.next(roofs.back(), t))
	check(_check_blocks(roofs, "paris") > 20, "endless route gets neighbours")


func test_atmosphere_is_visual_and_defaults_to_dusk() -> void:
	check("atmosphere" in Save.DEFAULTS, "atmosphere is a saved setting")
	check_eq(Save.DEFAULTS.atmosphere, "dusk")
	for mode in CityStyle.ATMOSPHERES:
		check(Atmosphere.lit_chance(mode) > 0.3 and Atmosphere.lit_chance(mode) < 0.8, mode + " lights are bounded")


func test_cosmetics_are_complete_and_localized() -> void:
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json"))
	var bs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/bs.json"))
	check(CollectionCatalog.CATS.size() >= 9, "nine painted cats")
	check(CollectionCatalog.SCARVES.size() >= 8, "eight wardrobe pieces")
	for id: String in CollectionCatalog.CATS:
		check_eq(CollectionCatalog.CATS[id].colors.size(), 4, id + " has a full coat")
	for id: String in CollectionCatalog.SCARVES:
		var item: Dictionary = CollectionCatalog.SCARVES[id]
		check(str(item.get("kind", "")) in ["scarf", "collar", "bandana", "bow", "beret", "flower"], id + " has a drawable kind")
		check_eq(item.colors.size(), 3, id + " has three fabric colours")
	for group in ["city", "cat", "scarf"]:
		for id: String in CollectionCatalog.entries(group):
			check(en.has("collection.item." + id) and bs.has("collection.item." + id), id + " is named in both languages")
	for mode in CityStyle.ATMOSPHERES:
		check(en.has("atmosphere." + mode) and bs.has("atmosphere." + mode), mode + " is named in both languages")


func test_menu_mode_is_a_known_save_key() -> void:
	check_eq(str(Save.DEFAULTS.get("menu_mode", "")), "endless", "home screen defaults to Endless")


func test_painted_roofs_fit_landing_corners_exactly() -> void:
	var g := {"top": Vector2(0, -40), "right": Vector2(70, -20), "front": Vector2(10, 15), "left": Vector2(-60, -5)}
	for city in CityStyle.CITIES:
		var names := ArtBuilding.names_for(city)
		check(names.size() >= 3, "%s has three painted building families" % city)
		for name in names:
			for flip in [false, true]:
				var c := ArtBuilding.calibration(name, flip)
				var roof_l := ArtBuilding._affine(c.top, c.left, c.front, g.top, g.left, g.front)
				var roof_r := ArtBuilding._affine(c.top, c.right, c.front, g.top, g.right, g.front)
				check(((roof_l * (c.left as Vector2)) - g.left).length() < 0.01, name + " left corner lands on the roof")
				check(((roof_r * (c.right as Vector2)) - g.right).length() < 0.01, name + " right corner lands on the roof")
				check(((roof_l * (c.top as Vector2)) - g.top).length() < 0.01, name + " top corner lands on the roof")
				check(((roof_r * (c.front as Vector2)) - g.front).length() < 0.01, name + " front corner lands on the roof")
				check(ArtBuilding.texture(name) != null, name + " texture loads")
		var a := ArtBuilding.pick(city, Rect2(0, 0, 3, 2), 11)
		check_eq(a, ArtBuilding.pick(city, Rect2(0, 0, 3, 2), 11), city + " pick is deterministic")


func test_every_cat_has_painted_art() -> void:
	for id: String in CollectionCatalog.CATS:
		check(CatArt.CATS.has(id), id + " maps to a painted character")
		var frames: Dictionary = CatArt.CATS[id].frames
		check(ResourceLoader.exists(str(frames.portrait.path)), id + " portrait exists")
		if CatArt.CATS[id].posed:
			for pose in CatArt.POSES:
				check(frames.has(pose) and ResourceLoader.exists(str(frames[pose].path)), id + " has pose " + pose)
