shader_type canvas_item;

const int RINGS_MAX = 16;

uniform float zoom = 1.0;
uniform vec2 centers[RINGS_MAX];
uniform vec3 gauges[RINGS_MAX];
uniform vec4 outline_colors[RINGS_MAX];
uniform float outline_widths[RINGS_MAX];
uniform vec4 event_colors[RINGS_MAX];
uniform float event_radii[RINGS_MAX];

uniform float radius;
uniform float gauge_radius;
uniform float gauge_width;
uniform float gauge_gap;
uniform float event_width;
uniform vec4 track_color;
uniform vec4 gauge_colors[3];

float stroke(float d, float r0, float r1, float aa) {
	return clamp((d - r0) / aa + 1.0, 0.0, 1.0) * clamp((r1 - d) / aa + 1.0, 0.0, 1.0);
}

vec4 premultiplied(vec4 c, float coverage) {
	float a = c.a * coverage;
	return vec4(c.rgb * a, a);
}

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	int i = clamp(int(UV.x), 0, RINGS_MAX - 1);
	vec2 v = local - centers[i];
	float d = length(v) / zoom;
	float aa = max(fwidth(local.x), 1e-4) / zoom;
	vec4 sum = vec4(0.0);
	float w = outline_widths[i];
	sum += premultiplied(outline_colors[i], stroke(d, radius - w * 0.5, radius + w * 0.5, aa));

	float band = stroke(d, gauge_radius - gauge_width * 0.5, gauge_radius + gauge_width * 0.5, aa);
	if (band > 0.0) {
		float third = TAU / 3.0;
		float turn = mod(atan(v.y, v.x) + PI * 0.5, TAU);
		int g = min(int(turn / third), 2);
		float length_px = (third - gauge_gap) * d;
		float along = (turn - float(g) * third - gauge_gap * 0.5) * d;
		float ends = clamp(along / aa + 0.5, 0.0, 1.0) * clamp((length_px - along) / aa + 0.5, 0.0, 1.0);
		float share = g == 0 ? gauges[i].x : (g == 1 ? gauges[i].y : gauges[i].z);
		float filled = share <= 0.0 ? 0.0
				: (share >= 1.0 ? 1.0 : clamp((share * length_px - along) / aa + 0.5, 0.0, 1.0));
		vec4 color = mix(premultiplied(track_color, 1.0), premultiplied(gauge_colors[g], 1.0), filled);
		sum += color * band * ends;
	}

	if (event_colors[i].a > 0.0) {
		float r = event_radii[i];
		sum += premultiplied(event_colors[i], stroke(d, r - event_width * 0.5, r + event_width * 0.5, aa));
	}
	COLOR *= sum.a > 0.0 ? vec4(sum.rgb / sum.a, min(sum.a, 1.0)) : vec4(0.0);
}
