shader_type canvas_item;
// Sarajevo Classic/Endless decor only: the near mahala ground (paving, tiles, plinths,
// lamps, trees) dissolves in across the same horizon band where the backdrop
// matte fades out, so the far edge of the paving block never cuts the skyline.
uniform float fade_start : hint_range(0.0, 1.0) = 0.54;
uniform float fade_end : hint_range(0.0, 1.0) = 0.60;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float k = smoothstep(fade_start, fade_end, SCREEN_UV.y);
	c.a *= k;
	COLOR = c;
}
