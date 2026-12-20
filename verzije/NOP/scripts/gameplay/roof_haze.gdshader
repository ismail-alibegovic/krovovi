shader_type canvas_item;
// City decor only: aerial perspective for houses near the top of the view.
// Houses the cat has already left climb toward the distant city as the camera
// follows the run; this tints them into the same dusk haze as the street
// floor's horizon, so their walls never end against the skyline or the sky.
// Below clear_from (the current and next roofs are always lower, see
// Backdrop.DECOR_HORIZON) nothing changes.
uniform float clear_from = 0.46;
uniform float full_at = 0.10;
uniform float amount = 0.62;
uniform vec4 haze : source_color = vec4(0.36, 0.33, 0.43, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float k = 1.0 - smoothstep(full_at, clear_from, SCREEN_UV.y);
	c.rgb = mix(c.rgb, haze.rgb, k * k * amount);
	COLOR = c;
}
