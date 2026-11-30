shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform vec4 paper : source_color = vec4(0.7412, 0.6863, 0.6588, 1.0);
uniform vec4 ink_a : source_color = vec4(0.0941, 0.0941, 0.1176, 1.0);
uniform vec4 ink_b : source_color = vec4(0.5608, 0.3569, 0.3569, 1.0);
uniform vec2 size_px = vec2(400.0, 540.0);
uniform float seed = 0.0;

uniform float contrast = 1.7;
uniform float roughness = 0.34;
uniform float clumping = 0.3;
uniform float thin = 0.3;
uniform float pinholes = 0.006;
uniform float specks = 0.003;
uniform float grain = 0.05;
uniform float scratch = 0.16;
uniform float edge_grey = 0.22;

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

void fragment() {
	vec3 src = texture(screen_texture, SCREEN_UV).rgb;
	vec2 p = UV * size_px;

	vec3 d = src - paper.rgb;
	vec3 da = ink_a.rgb - paper.rgb;
	vec3 db = ink_b.rgb - paper.rgb;
	float ta = clamp(dot(d, da) / dot(da, da), 0.0, 1.0);
	float tb = clamp(dot(d, db) / dot(db, db), 0.0, 1.0);
	bool is_a = length(d - da * ta) <= length(d - db * tb);
	vec3 ink = is_a ? ink_a.rgb : ink_b.rgb;
	float cover = is_a ? ta : tb;

	float low = smoothstep(0.45, 0.85, noise(p / 90.0 - seed));
	float amount = (cover * (1.0 - thin * low) - 0.5) * contrast + 0.5;
	amount += (hash(floor(p) + seed) - 0.5) * roughness;
	amount += (noise(p / 3.0 + seed) - 0.5) * clumping;
	amount -= step(1.0 - pinholes * (1.0 + 3.0 * low), hash(floor(p * 0.7) + seed * 3.0)) * cover;
	float dirty = smoothstep(0.55, 0.9, noise(p / 45.0 + seed * 11.0));
	amount = max(amount, step(1.0 - specks * dirty * 2.0, hash(floor(p / 1.5) + seed * 5.0)) * 0.85);
	vec3 col = mix(paper.rgb, ink, clamp(amount, 0.0, 1.0));

	col *= 1.0 - hash(floor(p * 0.5) + 17.0 + seed) * grain;
	float scratch_x = (0.2 + 0.6 * fract(seed * 0.37)) * size_px.x;
	float scratch_on = smoothstep(0.35, 0.65, noise(vec2(p.y / 30.0, seed)));
	col *= 1.0 - scratch * (1.0 - smoothstep(0.0, 0.9, abs(p.x - scratch_x))) * scratch_on;
	float edge = min(min(p.x, size_px.x - p.x), min(p.y, size_px.y - p.y));
	col *= 1.0 - edge_grey * (1.0 - smoothstep(0.0, 3.0 + 7.0 * noise(p / 14.0 + seed), edge));

	COLOR = vec4(col, 1.0);
}
