extends RefCounted
class_name DrawBatch
## Routes solid fills through CanvasItem.draw_primitive so adjacent quads and
## triangles can share the renderer's primitive batch. Lines, textures, and
## draw order remain the caller's responsibility.


static func rect(item: CanvasItem, rect: Rect2, color: Color, filled: bool = true, width: float = -1.0) -> void:
	if not filled:
		item.draw_rect(rect, color, false, width)
		return
	var a := rect.position
	var b := rect.end
	var points := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	var colors := PackedColorArray([color, color, color, color])
	item.draw_primitive(points, colors, PackedVector2Array(), null)


static func colored_polygon(item: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var colors := PackedColorArray()
	for _i in points.size():
		colors.append(color)
	polygon(item, points, colors)


static func polygon(item: CanvasItem, source: PackedVector2Array, source_colors: PackedColorArray) -> void:
	var points := source
	var input_colors := source_colors
	if points.size() > 3 and points[0].is_equal_approx(points[points.size() - 1]):
		points = points.slice(0, points.size() - 1)
		if input_colors.size() == source.size():
			input_colors = input_colors.slice(0, input_colors.size() - 1)
	if points.size() < 3:
		return
	var colors := PackedColorArray()
	if input_colors.size() == 1:
		for _i in points.size():
			colors.append(input_colors[0])
	elif input_colors.size() == points.size():
		colors = input_colors
	else:
		# Keep Godot's validation and error reporting for malformed input.
		item.draw_polygon(points, input_colors)
		return
	if points.size() == 3 or (points.size() == 4 and _is_convex_quad(points)):
		item.draw_primitive(points, colors, PackedVector2Array(), null)
		return
	var indices := Geometry2D.triangulate_polygon(points)
	if indices.is_empty():
		item.draw_polygon(points, colors)
		return
	for i in range(0, indices.size(), 3):
		var triangle := PackedVector2Array([points[indices[i]], points[indices[i + 1]], points[indices[i + 2]]])
		var triangle_colors := PackedColorArray([colors[indices[i]], colors[indices[i + 1]], colors[indices[i + 2]]])
		item.draw_primitive(triangle, triangle_colors, PackedVector2Array(), null)


static func _is_convex_quad(points: PackedVector2Array) -> bool:
	var turn := 0.0
	for i in 4:
		var a := points[i]
		var b := points[(i + 1) % 4]
		var c := points[(i + 2) % 4]
		var cross := (b - a).cross(c - b)
		if absf(cross) < 0.00001:
			continue
		if turn == 0.0:
			turn = signf(cross)
		elif turn * cross < 0.0:
			return false
	return turn != 0.0
