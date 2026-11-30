shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/bayer.gdshaderinc"

uniform vec4 cover_color : source_color = vec4(0.0941, 0.0941, 0.1176, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool revealing = false;
uniform float angle = 45.0;
uniform bool backwards = false;
uniform float aspect = 1.7778;
uniform float band = 0.45;
uniform int cell_px = 4;
uniform int matrix_level = 2;

void fragment() {
	vec2 dir = vec2(cos(radians(angle)), sin(radians(angle)));
	vec2 p = vec2(UV.x * aspect, UV.y);
	float c1 = aspect * dir.x;
	float c2 = dir.y;
	float lo = min(min(0.0, c1), min(c2, c1 + c2));
	float hi = max(max(0.0, c1), max(c2, c1 + c2));
	float x = (dot(p, dir) - lo) / max(hi - lo, 1e-5);
	if (backwards) {
		x = 1.0 - x;
	}
	float edge = progress * (1.0 + band);
	float behind = clamp((edge - x) / band, 0.0, 1.0);
	float cover = revealing ? 1.0 - behind : behind;
	float threshold = bayer_threshold(FRAGCOORD.xy, cell_px, matrix_level);
	COLOR = vec4(cover_color.rgb, cover > threshold ? 1.0 : 0.0);
}
