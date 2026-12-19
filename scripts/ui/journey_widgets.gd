class_name JourneyWidgets
extends RefCounted
## Small drawn pieces shared by the Journey screens: star icons and
## objective rows. Everything is drawn from the shared palette with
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
		var shown := earned and pop > 0.01
		if not shown or pop < 0.98:
			# Not (yet) earned: a clean outline, no grey fill behind it.
			var pts := PackedVector2Array()
			for k in 11:
				var ang := TAU * float(k) / 10.0 - PI * 0.5
				pts.append(c + Vector2(cos(ang), sin(ang)) * (r * 0.9 if k % 2 == 0 else r * 0.42))
			draw_polyline(pts, Pal.with_alpha(Pal.CREAM, 0.42 * (1.0 - clampf(pop, 0.0, 1.0) if shown else 1.0)), maxf(1.5, r * 0.08), true)
		if shown:
			var s := clampf(pop, 0.0, 1.25)
			if glow > 0.01:
				# A ring of light that widens and fades, with four sparkles:
				# no filled disc, so nothing muddy sits behind the star.
				var ring := r * (1.05 + 0.75 * (1.0 - glow))
				draw_arc(c, ring, 0.0, TAU, 40, Pal.with_alpha(Pal.AMBER, 0.75 * glow), maxf(1.5, r * 0.07), true)
				for k in 4:
					var ang := TAU * float(k) / 4.0 + PI * 0.25
					UiDraw.sparkle(self, c + Vector2.from_angle(ang) * ring * 1.12, r * 0.22 * glow, Pal.with_alpha(Pal.CREAM, 0.9 * glow))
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
