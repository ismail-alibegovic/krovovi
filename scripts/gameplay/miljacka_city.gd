extends Node2D
## A decorative Blender plate. No input, colliders, gameplay RNG or route changes.
## Native and Web use the same texture at the same calibrated world coordinates.
const IMAGE_PATH := "res://assets/cities/miljacka/district.webp"
const MANIFEST_PATH := "res://assets/cities/miljacka/plate.json"
var paint: Texture2D
var bounds: Rect2
var age := 0.0
var walkers: Array[Dictionary] = [
	{"a":Vector2(3.31,-1.33), "b":Vector2(3.31,2.42), "period":12.0, "offset":.58, "coat":Color("536172")},
	{"a":Vector2(9.33,6.51), "b":Vector2(9.33,9.05), "period":12.4, "offset":.23, "coat":Color("84695c")},
	{"a":Vector2(12.72,-3.66), "b":Vector2(16.08,-3.66), "period":16.0, "offset":.73, "coat":Color("495955")},
	{"a":Vector2(4.0,18.1), "b":Vector2(4.0,22.68), "period":15.0, "offset":.14, "coat":Color("79574d")}
]
const GROUND := -3.65
const CHIMNEYS := [Vector3(-2.08,-1.33,.55), Vector3(10.56,2.83,.54), Vector3(11.80,16.31,.48)]


func configure(authoritative: Array[RooftopGeometry]) -> bool:
	if not ResourceLoader.exists(IMAGE_PATH) or not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not data is Dictionary or not data.has("layout") or data.layout.size() != authoritative.size():
		return false
	for i in authoritative.size():
		var r := authoritative[i]
		var expected: Array = data.layout[i]
		var size := Vector2(r.def.width, r.def.depth)
		if not r.center.is_equal_approx(Vector2(expected[0], expected[1])) \
			or not size.is_equal_approx(Vector2(expected[2], expected[3])) \
			or not is_equal_approx(r.elevation, expected[4]) \
			or not r.landing_center.is_equal_approx(Vector2(expected[5], expected[6])):
			return false # Don't show mismatched artwork if someone edits the route.
	var image: Texture2D = load(IMAGE_PATH) as Texture2D
	if image == null:
		return false
	var rect: Array = data.rect
	bounds = Rect2(rect[0],rect[1],rect[2],rect[3])
	var plate := Sprite2D.new()
	plate.texture = image
	plate.centered = false
	plate.position = bounds.position
	plate.scale = bounds.size / image.get_size()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(plate)
	# Draw above the plate, below roofs, cat and HUD.
	plate.z_index = -1
	paint = image
	return true


func _process(delta: float) -> void:
	age = fposmod(age+delta,720.0)
	queue_redraw()


func _draw() -> void:
	if paint == null:
		return
	for person in walkers:
		var phase: float = fposmod(age/person.period+person.offset, 1.0)
		var step := phase*2.0 if phase<0.5 else 2.0-phase*2.0
		var p := Iso.project(person.a.lerp(person.b,step),GROUND)
		var swing := 1.9*sin(age*13.0)
		var coat: Color = person.coat
		draw_line(p,p+Vector2(7.0,2.0),Color(0.09,0.11,0.12,0.27),2.6,true)
		draw_line(p+Vector2(swing,0),p-Vector2(0,6),Color("363738"),1.35,true)
		draw_line(p+Vector2(-swing,0),p-Vector2(0,6),Color("444044"),1.35,true)
		draw_line(p-Vector2(0,4),p-Vector2(0,13),coat,3.7,true)
		draw_circle(p-Vector2(0,15.0),1.8,Color("a98469"),true,-1,true)
	for chimney in CHIMNEYS:
		var p := Iso.project(Vector2(chimney.x,chimney.y),chimney.z)
		for i in range(3):
			var phase := fposmod(age*.25+i/3.0,1.0)
			var x := phase*15.0+sin(phase*4.0)*3.0
			draw_circle(p+Vector2(x,-phase*25.0),1.9+phase*4.1,Color(.82,.77,.69,sin(phase*PI)*.105),true,-1,true)
