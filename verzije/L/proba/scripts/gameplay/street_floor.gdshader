shader_type canvas_item;
// KROVOVI continuous street floor (decor only; no collisions).
//
// One quad that always covers the whole view, drawn by the city ground in
// world space. Every pixel is unprojected to street level (the same 2:1
// dimetric projection as Iso.project, z = GRADE) and paved procedurally in
// the un-rebased world frame, so the stones never slide, seam or stream in:
// the floor is the same everywhere and costs one draw call. Near the
// horizon line it dissolves into dusk haze over the distant city.
//
// pattern 0 Sarajevo kaldrma: uneven river setts, slightly domed
// pattern 1 Istanbul: rounder basalt cobbles
// pattern 2 Paris: granite setts in running bond
// Stones sit on a finer lattice (density per axis) inside the STEP cells the
// walkway and alley overlays use, so overlays always line up with the joints.

const float UNIT = 46.0;
const float KY = 12.65; // UNIT * SLOPE * 0.5
const float Z_SCALE = 50.0;
const float GRADE = -2.58;
const float STEP = 0.42;

uniform int pattern = 0;
// Tile lattice anchor: world origin of the un-rebased frame, split into whole
// cells and a remainder so float precision never degrades in long runs.
uniform ivec2 origin_cells = ivec2(0, 0);
uniform vec2 origin_rem = vec2(0.0);
// Broad wear and damp noise, anchored the same way at their own scales.
uniform ivec2 wear_base = ivec2(0, 0);
uniform vec2 wear_off = vec2(0.0);
uniform ivec2 damp_base = ivec2(0, 0);
uniform vec2 damp_off = vec2(0.0);
const float WEAR_SCALE = 0.23;
const float DAMP_SCALE = 0.11;

uniform vec4 stone_dark : source_color = vec4(0.40, 0.36, 0.32, 1.0);
uniform vec4 stone_light : source_color = vec4(0.53, 0.47, 0.41, 1.0);
uniform vec4 joint : source_color = vec4(0.26, 0.23, 0.22, 1.0);
uniform vec4 worn : source_color = vec4(0.56, 0.50, 0.44, 1.0);
uniform float tone_spread = 0.8;
uniform ivec2 density = ivec2(2, 2);
uniform float joint_strength = 0.7;
uniform float inset = 0.075;
uniform float roundness = 0.16;

// Horizon (fractions of the screen height, 0 = top).
uniform float horizon_top = 0.30;
uniform float horizon_solid = 0.37;
uniform float haze_end = 0.56;
uniform float haze_amount = 0.5;
uniform vec4 haze : source_color = vec4(0.42, 0.38, 0.47, 1.0);
// Gentle darkening toward the bottom edge (the street under the viewer).
uniform float near_shade = 0.16;

varying vec2 world_px;

void vertex() {
	world_px = VERTEX;
}

vec2 unproject(vec2 s) {
	float h = (s.y + GRADE * Z_SCALE) / KY;
	float w = s.x / UNIT;
	return vec2((h + w) * 0.5, (h - w) * 0.5);
}

uint hash_u(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

float hash2(ivec2 k, uint salt) {
	uint h = hash_u(uint(k.x) * 0x9e3779b1u ^ hash_u(uint(k.y) + salt * 0x632be5abu));
	return float(h & 0xffffu) / 65535.0;
}

// Smooth value noise in cell space (for broad wear and damp patches).
float vnoise(vec2 p, ivec2 base, uint salt) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 k = ivec2(i) + base;
	float a = hash2(k, salt);
	float b = hash2(k + ivec2(1, 0), salt);
	float c = hash2(k + ivec2(0, 1), salt);
	float d = hash2(k + ivec2(1, 1), salt);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Rounded box signed distance; p relative to the box centre.
float rbox(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 g = unproject(world_px);
	// Cell coordinates in the un-rebased lattice.
	vec2 c = (g + origin_rem) / STEP;
	vec2 cf = floor(c);
	vec2 f = c - cf;
	// Stones live on a finer lattice inside each cell (density per axis).
	vec2 dens = vec2(density);
	vec2 c2 = cf * dens + f * dens;
	vec2 cf2 = floor(c2);
	vec2 f2 = c2 - cf2;
	ivec2 cell2 = ivec2(cf2) + origin_cells * density;

	ivec2 stone;
	vec2 local; // stone-local position in cell (STEP) units
	vec2 half_size;
	float radius;
	if (pattern == 2) {
		// Running bond: every other row shifted half a sett.
		float shift = (cell2.y % 2 == 0) ? 0.5 : 0.0;
		float su = floor(f2.x + shift);
		stone = ivec2(cell2.x + int(su), cell2.y);
		local = vec2(f2.x + shift - su - 0.5, f2.y - 0.5) / dens;
		half_size = vec2(0.5) / dens - vec2(inset);
		radius = roundness;
	} else {
		// Kaldrma (0) and basalt cobbles (1): uneven stones nudged off the
		// grid; cobbles are rounder.
		stone = cell2;
		vec2 j = vec2(hash2(stone, 7u), hash2(stone, 9u)) - vec2(0.5);
		local = (f2 - vec2(0.5) + j * 0.12) / dens;
		vec2 shrink = vec2(hash2(stone, 11u), hash2(stone, 12u)) * 0.11 / dens;
		half_size = vec2(0.5) / dens - vec2(inset) - shrink;
		radius = roundness + hash2(stone, 15u) * roundness * 0.5;
	}

	float d = rbox(local, half_size, min(radius, min(half_size.x, half_size.y)));
	float aa = max(fwidth(d), 0.0005);
	float body = 1.0 - smoothstep(-aa, aa, d);

	// Per-stone tone, with rare darker and rarer worn-pale stones.
	float h = hash2(stone, 1u);
	vec3 col = mix(stone_dark.rgb, stone_light.rgb, 0.5 + (h - 0.5) * tone_spread);
	float rare = hash2(stone, 13u);
	if (rare > 0.93) {
		col = mix(col, worn.rgb, 0.55);
	} else if (rare < 0.08) {
		col *= 0.84;
	}
	// Domed stone: lit from the upper left of the screen (-u, -v), shaded
	// toward the viewer; the bevel band is a fraction of the stone size.
	float bevel = 0.42 * min(half_size.x, half_size.y);
	float edge = 1.0 - smoothstep(-bevel, 0.0, d);
	vec2 n = normalize(local / max(half_size, vec2(0.01)) + vec2(1e-5));
	float lightk = dot(n, normalize(vec2(-1.0, -1.0)));
	col *= 1.0 + (1.0 - edge) * lightk * 0.26;
	col *= 0.92 + 0.08 * edge;

	// Broad variation: worn lanes and damp patches, world anchored.
	float wear = vnoise(cf * WEAR_SCALE + f * WEAR_SCALE + wear_off, wear_base, 17u);
	float damp = vnoise(cf * DAMP_SCALE + f * DAMP_SCALE + damp_off, damp_base, 29u);
	col = mix(col, worn.rgb, smoothstep(0.55, 0.95, wear) * 0.3);
	col *= 0.86 + 0.18 * smoothstep(0.15, 0.85, damp);

	vec3 mortar = mix(stone_dark.rgb, joint.rgb, joint_strength) * (0.92 + 0.10 * wear);
	vec3 rgb = mix(mortar, col, body);

	// Depth: darker underfoot, hazier toward the horizon.
	float sy = SCREEN_UV.y;
	rgb *= 1.0 - near_shade * smoothstep(0.62, 1.05, sy);
	float far = 1.0 - smoothstep(horizon_solid, haze_end, sy);
	float edge_haze = 1.0 - smoothstep(horizon_top, horizon_solid, sy);
	rgb = mix(rgb, haze.rgb, clamp(far * far * haze_amount + edge_haze * 0.4, 0.0, 1.0));
	// Allow the roofs to read against a quiet, cool ground plane.
	float detail = smoothstep(0.39,0.94,sy);
	vec3 alley = mix(vec3(0.285,0.238,0.286),vec3(0.135,0.155,0.222),detail);
	// Sparse paved lanes, aligned to the same city grid as the houses.
	vec2 block = abs(fract((g+vec2(2.6,1.2))/9.8)-0.5)*9.8;
	float lane = min(block.x,block.y);
	float stones = 1.0-smoothstep(0.94,1.02,lane);
	float curb_edge = 1.0-smoothstep(0.015,0.11,abs(lane-1.12));
	alley += (wear*0.055 + damp*0.034 - 0.05);
	alley += vec3(0.076,0.059,0.047)*(stones+0.84*curb_edge);
	alley += vec3(0.059,0.037,0.016)*smoothstep(0.51,0.93,damp)*stones;
	rgb = mix(alley, rgb, 0.11 + detail * 0.28);
	float alpha = smoothstep(horizon_top, horizon_solid, sy);
	COLOR = vec4(rgb, alpha);
}
