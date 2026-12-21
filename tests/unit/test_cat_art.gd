extends TestCase
## Painted art of every cat: a full key-pose set with calibration, and the
## derived coats (tools/art/cat_poses.py) keep the ginger silhouette, so paw
## contact, pivot, scarf anchors and the in-game size match exactly.

# Key poses are painted on a ~444 px square (some sources are 443 px).
const POSE_SIZE := 444.0
const DERIVED := ["calico", "siamese", "tabby"]


func _alpha_image(path: String) -> Image:
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	return img


func test_every_cat_has_a_full_pose_set() -> void:
	for cat_id: String in CollectionCatalog.CATS:
		var art: Dictionary = CatArt.CATS.get(cat_id, {})
		if not check(not art.is_empty(), "%s has painted art" % cat_id):
			continue
		check(bool(art.posed), "%s has key poses" % cat_id)
		var frames: Dictionary = art.frames
		check(frames.has("portrait"), "%s keeps its portrait" % cat_id)
		for pose: String in CatArt.POSES:
			if not check(frames.has(pose), "%s has pose %s" % [cat_id, pose]):
				continue
			var f: Dictionary = frames[pose]
			for key: String in ["path", "foot", "crown", "neck", "height", "center"]:
				check(f.has(key), "%s/%s has %s" % [cat_id, pose, key])
			check(ResourceLoader.exists(f.path), "%s/%s texture exists" % [cat_id, pose])
			var tex := load(f.path) as Texture2D
			check(tex != null and absf(tex.get_width() - POSE_SIZE) <= 1.0 and absf(tex.get_height() - POSE_SIZE) <= 1.0, "%s/%s is a %d px key pose" % [cat_id, pose, int(POSE_SIZE)])
			check(float(f.height) > 200.0 and Vector2(f.foot).y > Vector2(f.crown).y, "%s/%s calibration is sane" % [cat_id, pose])


func test_derived_coats_keep_the_ginger_silhouette() -> void:
	var base: Dictionary = CatArt.CATS["orange"].frames
	for cat_id: String in DERIVED:
		var frames: Dictionary = CatArt.CATS[cat_id].frames
		for pose: String in CatArt.POSES:
			for key: String in ["foot", "crown", "neck", "height", "center"]:
				check_eq(frames[pose][key], base[pose][key], "%s/%s %s" % [cat_id, pose, key])
			var a := _alpha_image(str(frames[pose].path))
			var b := _alpha_image(str(base[pose].path))
			if not check(a != null and b != null and a.get_size() == b.get_size(), "%s/%s images load" % [cat_id, pose]):
				continue
			var mismatch := 0
			var opaque := 0
			for y in range(1, b.get_height(), 4):
				for x in range(1, b.get_width(), 4):
					var ab := b.get_pixel(x, y).a8
					if ab > 0:
						opaque += 1
					if absi(a.get_pixel(x, y).a8 - ab) > 1:
						mismatch += 1
			check(opaque > 1500, "%s/%s has a body" % [cat_id, pose])
			check_eq(mismatch, 0, "%s/%s alpha matches ginger" % [cat_id, pose])


func test_every_state_shows_a_painted_pose() -> void:
	for cat_id: String in CollectionCatalog.CATS:
		var cat := Cat.new()
		cat.set_costume(cat_id, "dusk")
		check(cat.has_painted_art(), "%s draws painted art" % cat_id)
		var frames: Dictionary = CatArt.CATS[cat_id].frames
		for s: int in Cat.State.values():
			cat.set_state(s)
			for progress: float in [0.25, 0.75]:
				cat.flight_progress = progress
				for t: float in [0.0, 0.3]:
					cat.state_time = t
					var pose := cat.sprite_pose()
					check(frames.has(pose), "%s state %d shows %s" % [cat_id, s, pose])
		cat.free()
