shader_type canvas_item;
render_mode blend_disabled;

const float VALLEY_FLOOR = 0.04;
const float VALLEY_SIDE = 0.15;
const float HILLS_TO = 0.45;
const float HILL_RISE = 0.35;
const float NOISE_HEIGHT = 0.3;
const float NOISE_FREQUENCY = 1.3;
const float LOWLAND_HILLS = 0.45;
const float BLEND = 0.04;
const float TERRACE = 0.09;
const float TERRACE_EDGE = 0.06;

uniform vec4 segments[160];
uniform vec2 segment_heights[160];
uniform int segment_count = 0;
uniform vec3 towns[16];
uniform int town_count = 0;
uniform vec2 outward = vec2(0.0, 1.0);
uniform vec2 noise_offset;
uniform float map_aspect = 1.8;

uniform vec2 area_origin;
uniform vec2 area_size;
uniform vec2 layout_origin;
uniform vec2 layout_size;

uniform float interval = 0.05;
uniform vec4 line_color : source_color;
uniform float line_width = 2.0;

vec3 permute(vec3 x) {
	return mod((x * 34.0 + 1.0) * x, 289.0);
}

float simplex(vec2 v) {
	const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = x0.x > x0.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;
	i = mod(i, 289.0);
	vec3 p = permute(permute(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;
	vec3 x = 2.0 * fract(p * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 a0 = x - floor(x + 0.5);
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 130.0 * dot(m, g);
}

vec2 to_segment(vec2 p, vec4 s) {
	vec2 ab = s.zw - s.xy;
	float t = clamp(dot(p - s.xy, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
	return vec2(distance(p, s.xy + ab * t), t);
}

float height_at(vec2 location) {
	vec2 p = vec2(location.x * map_aspect, location.y);

	float nearest = 1e9;
	for (int i = 0; i < segment_count; i++) {
		nearest = min(nearest, to_segment(p, segments[i]).x);
	}
	float weight_sum = 0.0;
	float floor_sum = 0.0;
	for (int i = 0; i < segment_count; i++) {
		vec2 st = to_segment(p, segments[i]);
		float w = exp((nearest - st.x) / BLEND);
		weight_sum += w;
		floor_sum += w * mix(segment_heights[i].x, segment_heights[i].y, st.y);
	}
	float valley_floor = floor_sum / max(weight_sum, 1e-6);
	float from_valley = nearest - BLEND * log(max(weight_sum, 1.0));

	float side = smoothstep(VALLEY_FLOOR, VALLEY_FLOOR + VALLEY_SIDE, from_valley);
	float hills = smoothstep(VALLEY_FLOOR, HILLS_TO, from_valley);
	float upland = mix(LOWLAND_HILLS, 1.0, clamp(0.5 - dot(location - 0.5, outward), 0.0, 1.0));
	vec2 q = p * NOISE_FREQUENCY + noise_offset;
	float noise = (0.67 * simplex(q) + 0.33 * simplex(q * 2.0 + vec2(17.3, -9.1))) * 0.5 + 0.5;
	float h = valley_floor + upland * (HILL_RISE * hills + NOISE_HEIGHT * noise * side);

	for (int i = 0; i < town_count; i++) {
		h = mix(towns[i].z, h, smoothstep(TERRACE, TERRACE + TERRACE_EDGE, distance(p, towns[i].xy)));
	}
	return h;
}

void fragment() {
	vec2 px = area_origin + UV * area_size;
	float h = height_at((px - layout_origin) / layout_size);

	float level = h / interval;
	float levels_per_px = fwidth(level);
	float px_to_line = abs(fract(level + 0.5) - 0.5) / max(levels_per_px, 1e-6);
	float alpha = 1.0 - smoothstep(line_width * 0.5 - 0.5, line_width * 0.5 + 0.5, px_to_line);
	alpha *= step(1e-5, levels_per_px) * (1.0 - smoothstep(0.15, 0.35, levels_per_px));

	float a = line_color.a * alpha;
	COLOR = vec4(line_color.rgb * a, a);
}
