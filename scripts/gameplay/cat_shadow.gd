class_name CatShadow
extends Node2D
## Soft isometric contact shadow under the cat. The game keeps it on the
## ground plane while the cat is airborne so jumps read clearly in depth.

var amount: float = 1.0:
	set(v):
		amount = clampf(v, 0.0, 1.0)
		queue_redraw()
var foot_scale: float = 1.0:
	set(v):
		foot_scale = clampf(v, 0.3, 1.6)
		queue_redraw()


func _ready() -> void:
	z_index = 2900


func _draw() -> void:
	if amount <= 0.01:
		return
	# Squash vertically so the circles read as shadows on the iso ground plane.
	# Tuned to Cat.SPRITE_HEIGHT so the contact shadow hugs the smaller cat.
	var s := foot_scale * Cat.SPRITE_HEIGHT / 100.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, 58.0 * s, Pal.with_alpha(Pal.CHARCOAL, 0.10 * amount))
	draw_circle(Vector2.ZERO, 43.0 * s, Pal.with_alpha(Pal.DEEP_NAVY, 0.22 * amount))
	draw_circle(Vector2(0.0, 3.0), 31.0 * s, Pal.with_alpha(Pal.CHARCOAL, 0.26 * amount))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
