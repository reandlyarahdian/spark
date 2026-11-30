shader_type canvas_item;

#include "res://shaders/bayer.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform int cell_px = 4;
uniform int matrix_level = 2;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float threshold = bayer_threshold(FRAGCOORD.xy, cell_px, matrix_level);
	COLOR = vec4(c.rgb, amount > threshold ? c.a : 0.0);
}
