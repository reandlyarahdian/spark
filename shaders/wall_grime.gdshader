shader_type canvas_item;
render_mode blend_mul;

uniform vec2 size_px = vec2(1152.0, 648.0);
uniform float seed = 0.0;
uniform vec2 brick = vec2(60.0, 22.0);
uniform float mortar = 3.0;
uniform vec4 brick_tint : source_color = vec4(0.9, 0.82, 0.8, 1.0);
uniform float brick_vary = 0.14;
uniform float chipping = 1.6;
uniform float patches = 0.2;
uniform float texture_depth = 0.2;
uniform float grit = 0.18;
uniform float pits = 0.35;
uniform float streaks = 0.1;
uniform float vignette = 0.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += noise(p) * weight;
		p = p * 2.03 + vec2(17.0, 9.0);
		weight *= 0.5;
	}
	return sum / 0.9375;
}

void fragment() {
	vec2 p = UV * size_px;

	vec2 q = p / brick;
	q.x += mod(floor(q.y), 2.0) * 0.5;
	vec2 cell = floor(q);
	vec2 inside = (q - cell) * brick;
	float edge = min(min(inside.x, brick.x - inside.x), min(inside.y, brick.y - inside.y));
	edge += (noise(p / 2.5 + seed) - 0.5) * 2.0 * chipping;
	float face = smoothstep(mortar * 0.5 - 0.6, mortar * 0.5 + 0.6, edge);
	vec3 brick_col = brick_tint.rgb * (1.0 - brick_vary * hash(cell + seed));
	vec3 wall = mix(vec3(1.0), brick_col, face);

	float shade = patches * smoothstep(0.35, 0.8, fbm(p / 160.0 + seed));
	shade += texture_depth * fbm(p / 3.0 + seed * 3.0);
	shade += grit * hash(floor(p) + seed);
	shade += pits * step(0.993, hash(floor(p / 2.0) + seed * 7.0));
	float run = noise(vec2(p.x / 7.0, p.y / 240.0) + seed * 2.0);
	float wet_above = smoothstep(0.55, 0.8, noise(vec2(p.x / 120.0, seed)));
	shade += streaks * smoothstep(0.6, 0.95, run) * wet_above * (1.0 - UV.y * 0.7);

	vec2 from_centre = (UV - 0.5) * vec2(size_px.x / size_px.y, 1.0);
	float dark = vignette * smoothstep(0.3, 1.05, length(from_centre));
	COLOR = vec4(wall * (1.0 - shade) * (1.0 - dark), 1.0);
}
