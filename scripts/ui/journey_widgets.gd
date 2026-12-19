class_name JourneyWidgets
extends RefCounted
## Small drawn pieces shared by the Journey screens: star icons, objective
## rows and the chapter path. Everything is drawn from the shared palette with
## UiDraw, like the rest of the interface.


## One star: amber when earned, a faint outline when not.
class StarIcon:
	extends Control
	var earned := false:
		set(v):
			earned = v
			queue_redraw()
	## 0..1 pop-in amount; drawn at full size when 1.
	var pop := 1.0:
		set(v):
			pop = v
			queue_redraw()
	var glow := 0.0:
		set(v):
			glow = v
			queue_redraw()

	func _init(p_size: float = 30.0) -> void:
		custom_minimum_size = Vector2(p_size, p_size)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		if glow > 0.01:
			draw_circle(c, r * (1.0 + 0.5 * glow), Pal.with_alpha(Pal.AMBER, 0.16 * glow))
		UiDraw.star(self, c, r * 0.98, Pal.with_alpha(Pal.CREAM, 0.16))
		UiDraw.star(self, c, r * 0.78, Pal.with_alpha(Pal.MIDNIGHT, 0.85))
		if earned and pop > 0.01:
			var s := clampf(pop, 0.0, 1.25)
			UiDraw.star(self, c, r * 0.98 * s, Pal.AMBER)
			UiDraw.star(self, c + Vector2(-r * 0.14, -r * 0.18) * s, r * 0.34 * s, Pal.with_alpha(Pal.CREAM, 0.55))


## "★  Land 3 Perfect jumps" — one objective line.
class ObjectiveRow:
	extends HBoxContainer
	var star: StarIcon
	var label: Label

	func _init() -> void:
		add_theme_constant_override("separation", 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		star = StarIcon.new(28.0)
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(star)
		label = Typo.label("", Typo.ui_medium(), 22, Pal.with_alpha(Pal.CREAM, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)

	func set_objective(text: String, earned: bool) -> void:
		label.text = text
		star.earned = earned
		label.add_theme_color_override("font_color", Pal.CREAM if earned else Pal.with_alpha(Pal.CREAM, 0.72))


## The winding chapter path: one medallion per level slot, joined by a dotted
## rooftop trail. Tapping a medallion selects that level.
class ChapterPath:
	extends Control
	signal level_selected(number: int)

	## Per slot: {"number", "unlocked", "cleared", "stars", "current", "milestone"}.
	var nodes: Array[Dictionary] = []
	var selected := 1
	## Count of further, not yet authored levels hinted after the last node.
	var more := 0
	var _t := 0.0
	var _press_index := -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func set_nodes(p_nodes: Array[Dictionary], p_selected: int, p_more: int) -> void:
		nodes = p_nodes
		selected = p_selected
		more = p_more
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	## Medallion centres: a gentle zig-zag across the card, like stepping
	## from roof to roof down the hill.
	func node_center(i: int) -> Vector2:
		var count := maxi(nodes.size(), 1)
		var w := size.x
		var h := size.y
		var t := float(i) / float(maxi(count - 1, 1))
		var x := w * (0.14 + 0.72 * t)
		var y := h * (0.36 if i % 2 == 0 else 0.68)
		if count == 1:
			x = w * 0.5
		return Vector2(x, y)

	func node_radius(i: int) -> float:
		var base := clampf(size.y * 0.15, 26.0, 40.0)
		return base * (1.22 if nodes[i].get("milestone", false) else 1.0)

	func _gui_input(event: InputEvent) -> void:
		var pos := Vector2.INF
		var pressed := false
		if event is InputEventScreenTouch:
			pos = event.position
			pressed = event.pressed
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			pos = event.position
			pressed = event.pressed
		else:
			return
		var hit := _hit(pos)
		if pressed:
			_press_index = hit
		elif hit >= 0 and hit == _press_index:
			var number := int(nodes[hit].number)
			if number != selected:
				Audio.play_sfx("ui_click", 0.04, -3.0)
			selected = number
			level_selected.emit(number)
			queue_redraw()
		if not pressed:
			_press_index = -1
		accept_event()

	func _hit(pos: Vector2) -> int:
		for i in nodes.size():
			if pos.distance_to(node_center(i)) <= node_radius(i) + 16.0:
				return i
		return -1

	func _draw() -> void:
		if nodes.is_empty() or size.x < 10.0:
			return
		# Trail between medallions: soft dashed line, warm where travelled.
		for i in range(nodes.size() - 1):
			var a := node_center(i)
			var b := node_center(i + 1)
			var travelled: bool = nodes[i].cleared
			var col := Pal.with_alpha(Pal.AMBER, 0.55) if travelled else Pal.with_alpha(Pal.CREAM, 0.16)
			_dashes(a, b, node_radius(i) + 6.0, node_radius(i + 1) + 6.0, col)
		if more > 0:
			var last := node_center(nodes.size() - 1)
			var r := node_radius(nodes.size() - 1)
			for k in 3:
				var p := last + Vector2(r + 18.0 + k * 13.0, -10.0 - k * 6.0)
				if p.x < size.x - 6.0:
					draw_circle(p, 2.6, Pal.with_alpha(Pal.CREAM, 0.22 - k * 0.05))
		for i in nodes.size():
			_draw_node(i)

	func _dashes(a: Vector2, b: Vector2, trim_a: float, trim_b: float, col: Color) -> void:
		var dir := (b - a).normalized()
		var start := a + dir * trim_a
		var end := b - dir * trim_b
		var length := start.distance_to(end)
		var d := 0.0
		while d < length:
			var p0 := start + dir * d
			var p1 := start + dir * minf(d + 7.0, length)
			draw_line(p0, p1, col, 2.5, true)
			d += 14.0

	func _draw_node(i: int) -> void:
		var n: Dictionary = nodes[i]
		var c := node_center(i)
		var r := node_radius(i)
		var unlocked: bool = n.unlocked
		var is_selected: bool = int(n.number) == selected
		var current: bool = n.current
		if current:
			var pulse := 0.5 + 0.5 * sin(_t * 2.4)
			draw_circle(c, r + 10.0 + 4.0 * pulse, Pal.with_alpha(Pal.AMBER, 0.08 + 0.08 * pulse))
		if is_selected:
			draw_arc(c, r + 7.0, 0.0, TAU, 48, Pal.with_alpha(Pal.AMBER, 0.85), 2.5, true)
		var fill := Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.55) if unlocked else Pal.with_alpha(Pal.MIDNIGHT, 0.7)
		draw_circle(c, r, fill)
		var rim := Pal.with_alpha(Pal.AMBER, 0.9) if n.cleared else (Pal.with_alpha(Pal.CREAM, 0.42) if unlocked else Pal.with_alpha(Pal.CREAM, 0.14))
		draw_arc(c, r, 0.0, TAU, 48, rim, 2.0, true)
		if n.milestone:
			UiDraw.diamond(self, c + Vector2(0, -r - 1.0), 6.0, Pal.AMBER if unlocked else Pal.with_alpha(Pal.CREAM, 0.3))
		var font: Font = Typo.heading()
		var fs := int(r * 0.95)
		if unlocked:
			var txt := str(n.number)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(c.x - tw * 0.5, c.y + fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.CREAM)
		else:
			_lock(c, r * 0.36, Pal.with_alpha(Pal.CREAM, 0.38))
		# Three small stars under the medallion.
		var sr := clampf(r * 0.24, 6.0, 9.0)
		for k in 3:
			var p := c + Vector2((k - 1) * sr * 2.3, r + sr + 6.0)
			UiDraw.star(self, p, sr, Pal.AMBER if k < int(n.stars) else Pal.with_alpha(Pal.CREAM, 0.16 if unlocked else 0.08))

	func _lock(c: Vector2, s: float, col: Color) -> void:
		draw_arc(c + Vector2(0, -s * 0.35), s * 0.62, PI, TAU, 16, col, 2.2, true)
		draw_line(c + Vector2(-s * 0.62, -s * 0.35), c + Vector2(-s * 0.62, 0.0), col, 2.2, true)
		draw_line(c + Vector2(s * 0.62, -s * 0.35), c + Vector2(s * 0.62, 0.0), col, 2.2, true)
		UiDraw.round_rect(self, Rect2(c + Vector2(-s, 0.0), Vector2(s * 2.0, s * 1.4)), 4, col)
