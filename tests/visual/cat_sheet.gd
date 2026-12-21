extends Node2D
## Animation sheet of all six cats, rendered by the real Cat node (painted key
## pose, squash/stretch, breathing, scarf) for every phase of a jump.
##
##   godot --path . --resolution 1680x960 res://tests/visual/cat_sheet.tscn -- --out=/abs/sheet.png
##
## Rows: coats; columns: idle, blink, charge 40 %, full charge, push-off,
## rise, flight, pre-landing, landing, Perfect, teeter, fall.

const COLUMNS := [
	["idle", Cat.State.IDLE, 0.0, 0.0, 0.6],
	["blink", Cat.State.IDLE, 0.0, 0.0, -1.0],
	["charge", Cat.State.CHARGING, 0.4, 0.0, 0.2],
	["full", Cat.State.FULL, 1.0, 0.0, 0.2],
	["push-off", Cat.State.TAKEOFF, 0.0, 0.0, 0.02],
	["rise", Cat.State.AIRBORNE, 0.0, 0.2, 0.1],
	["flight", Cat.State.AIRBORNE, 0.0, 0.45, 0.2],
	["pre-landing", Cat.State.AIRBORNE, 0.0, 0.85, 0.3],
	["landing", Cat.State.LANDING, 0.0, 0.0, 0.05],
	["perfect", Cat.State.PERFECT, 0.0, 0.0, 0.3],
	["teeter", Cat.State.TEETER, 0.0, 0.0, 0.2],
	["fall", Cat.State.FALLING, 0.0, 0.0, 0.3],
]
const CELL := Vector2(130, 150)

var out := ""
var cats: Array[Cat] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	RenderingServer.set_default_clear_color(Color("1d2741"))
	var row := 0
	for cat_id: String in CollectionCatalog.CATS:
		var label := Label.new()
		label.text = cat_id
		label.position = Vector2(8, 40 + row * CELL.y + CELL.y * 0.5)
		add_child(label)
		for col in COLUMNS.size():
			var spec: Array = COLUMNS[col]
			var cat := Cat.new()
			add_child(cat)
			cat.set_costume(cat_id, "dusk")
			cat.position = Vector2(110 + col * CELL.x + CELL.x * 0.5, 40 + (row + 1) * CELL.y - 18)
			cat.set_state(spec[1])
			cat.set_charge(spec[2])
			cat.flight_progress = spec[3]
			cat.set_meta("hold", spec[4])
			cat.set_process(false)
			cats.append(cat)
		row += 1
	for col in COLUMNS.size():
		var head := Label.new()
		head.text = COLUMNS[col][0]
		head.position = Vector2(110 + col * CELL.x + 30, 8)
		add_child(head)
	# Advance each cat's own clock to its column's moment, then capture.
	for cat in cats:
		var hold: float = cat.get_meta("hold")
		var t := 0.0
		while t < hold:
			cat._process(1.0 / 60.0)
			t += 1.0 / 60.0
		if hold < 0.0:
			cat._blink_t = 0.085 # eyes fully closed
		cat.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not out.is_empty() and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(out)
		print("CAT_SHEET ", out)
	TestExit.quit(self, 0)
