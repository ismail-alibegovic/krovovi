shader_type canvas_item;
// City decor only: the street details (walkways, alley lanes, plinths, props)
// dissolve into the same horizon haze as the street floor, so nothing at
// street level is ever drawn over the distant city or the sky.
uniform float fade_start : hint_range(0.0, 1.0) = 0.306;
uniform float fade_end : hint_range(0.0, 1.0) = 0.38;
uniform float haze_end : hint_range(0.0, 1.0) = 0.62;
uniform float haze_amount : hint_range(0.0, 1.0) = 0.55;
uniform vec4 haze : source_color = vec4(0.35, 0.32, 0.41, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float sy = SCREEN_UV.y;
	float far = 1.0 - smoothstep(fade_end, haze_end, sy);
	c.rgb = mix(c.rgb, haze.rgb, far * far * haze_amount);
	c.a *= smoothstep(fade_start, fade_end, sy);
	COLOR = c;
}
