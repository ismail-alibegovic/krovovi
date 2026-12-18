shader_type canvas_item;
// Sarajevo Classic/Endless decor only: dissolves the lower matte painting of the
// backdrop into the full-bleed ground plane drawn behind it, so the skyline
// reads as a far horizon instead of ending on a hard edge behind the roofs.
uniform float fade_start : hint_range(0.0, 1.0) = 0.46;
uniform float fade_end : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float k = 1.0 - smoothstep(fade_start, fade_end, SCREEN_UV.y);
	c.a *= k;
	COLOR = c;
}
