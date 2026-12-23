class_name PulseTerrace
extends Rooftop
## Keep the original Rooftop's moving props, glow and fracture children live.
## Draw the hundreds of static facade primitives once per distinct terrace.
var picture: Texture2D
const OFFSET := Vector2(244, 120)

func setup_picture(g: RooftopGeometry, cache: Node) -> void:
	sarajevo_facade = PulseRoute.FACES[g.step_index % PulseRoute.CYCLE % PulseRoute.FACES.size()]
	setup(g)
	set_grounded(-2.75)
	if DisplayServer.get_name() == "headless":
		return
	var key := "tile_%d_%d_%d_%d" % [sarajevo_facade,def.style,roundi(def.width*100),roundi(g.elevation*100)]
	var sheet := cache.get_node_or_null(key) as SubViewport
	if sheet == null:
		sheet = SubViewport.new()
		sheet.name = key
		sheet.size = Vector2i(488,500)
		sheet.transparent_bg = true
		sheet.disable_3d = true
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
		cache.add_child(sheet)
		var art := Rooftop.new()
		art.sarajevo_facade = sarajevo_facade
		sheet.add_child(art)
		art.setup(g)
		art.position = OFFSET
		art.set_grounded(street_z)
		if art._motion != null:
			art._motion.hide()
			art._motion.set_process(false)
	picture = sheet.get_texture()

func _draw() -> void:
	if picture:
		draw_texture(picture, -OFFSET)
