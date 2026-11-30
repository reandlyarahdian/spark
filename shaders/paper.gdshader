shader_type canvas_item;

uniform vec4 paper : source_color = vec4(0.7412, 0.6863, 0.6588, 1.0);
uniform vec4 ink : source_color = vec4(0.0941, 0.0941, 0.1176, 1.0);
uniform vec2 size_px = vec2(1152.0, 648.0);
uniform float seed = 0.0;

uniform float tone = 0.06;
uniform float fibres = 0.035;
uniform float grain = 0.08;
uniform float damp = 0.07;
uniform float specks = 0.0018;
uniform float scratch = 0.12;
uniform float edge_grey = 0.3;
uniform float edge_width = 18.0;
uniform vec4 page_rect = vec4(0.0);
uniform vec4 quiet_rect = vec4(0.0);
uniform float quiet = 0.25;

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
	vec3 col = paper.rgb;
	float into_quiet = -1e4;
	if (quiet_rect.z > 0.0) {
		vec2 into = min(p - quiet_rect.xy, quiet_rect.xy + quiet_rect.zw - p);
		into_quiet = min(into.x, into.y);
	}
	float mess = mix(1.0, quiet, smoothstep(0.0, 24.0, into_quiet));

	col *= 1.0 + (fbm(p / 260.0 + seed) - 0.5) * 2.0 * tone;
	vec2 along = vec2(p.x * 0.94 + p.y * 0.34, p.y * 0.94 - p.x * 0.34);
	col *= 1.0 - fibres * smoothstep(0.7, 0.95, noise(vec2(along.x / 16.0, along.y / 1.2) + seed));
	col *= 1.0 + (hash(floor(p) + seed) - 0.5) * grain;
	float dry = 1.0 - smoothstep(4.0, 40.0, abs(into_quiet) + 24.0 * (noise(p / 50.0 + seed * 3.0) - 0.5));
	float wet = fbm(p / 150.0 - seed * 2.0) - (0.62 + 0.45 * dry);
	float inside = smoothstep(-0.005, 0.005, wet);
	float tide = 1.0 - smoothstep(0.0, max(0.012, 2.0 * fwidth(wet)), abs(wet));
	col *= 1.0 - damp * mix(1.0, quiet, step(0.0, into_quiet)) * (inside + 2.0 * tide);

	float dirty = smoothstep(0.55, 0.9, noise(p / 70.0 + seed * 11.0));
	float speck = step(1.0 - specks * dirty * 3.0, hash(floor(p / 1.5) + seed * 5.0));
	speck *= step(hash(floor(p / 1.5) + seed * 7.0), mess);
	col = mix(col, ink.rgb, speck * 0.8);

	float scratch_x = (0.15 + 0.7 * fract(seed * 0.37)) * size_px.x;
	float scratch_on = smoothstep(0.35, 0.65, noise(vec2(p.y / 40.0, seed)));
	col *= 1.0 - scratch * mess * (1.0 - smoothstep(0.0, 0.9, abs(p.x - scratch_x))) * scratch_on;

	vec4 sheet = page_rect.z > 0.0 ? page_rect : vec4(vec2(0.0), size_px);
	vec2 into_sheet = min(p - sheet.xy, sheet.xy + sheet.zw - p);
	float edge = min(into_sheet.x, into_sheet.y);
	float band = edge_width * (0.4 + 1.2 * noise(p / 35.0 + seed));
	col *= 1.0 - edge_grey * (1.0 - smoothstep(0.0, band, edge));

	COLOR = vec4(col, 1.0);
}
