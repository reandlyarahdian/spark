shader_type spatial;
render_mode unshaded;

uniform vec3 body_color : source_color = vec3(0.741, 0.686, 0.659);
uniform vec3 shade_color : source_color = vec3(0.271, 0.239, 0.204);
uniform vec3 pip_color : source_color = vec3(0.094, 0.094, 0.118);
uniform vec3 light_dir = vec3(-0.35, 1.0, 0.5);
uniform float darkest = 0.5;
uniform float pip_radius = 0.09;
uniform float inset = 0.25;

varying float face_value;
varying vec3 world_normal;

void vertex() {
	face_value = UV2.x;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float pip(vec2 uv, vec2 at) {
	float d = length(uv - at) - pip_radius;
	float aa = fwidth(d);
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	int v = int(face_value + 0.5);
	float a = inset;
	float b = 1.0 - inset;
	vec2 uv = UV;
	float ink = 0.0;
	if (v == 1 || v == 3 || v == 5) {
		ink = max(ink, pip(uv, vec2(0.5)));
	}
	if (v >= 2) {
		ink = max(ink, pip(uv, vec2(a, a)));
		ink = max(ink, pip(uv, vec2(b, b)));
	}
	if (v >= 4) {
		ink = max(ink, pip(uv, vec2(b, a)));
		ink = max(ink, pip(uv, vec2(a, b)));
	}
	if (v == 6) {
		ink = max(ink, pip(uv, vec2(a, 0.5)));
		ink = max(ink, pip(uv, vec2(b, 0.5)));
	}
	vec3 l = normalize(light_dir);
	float lit = clamp(dot(normalize(world_normal), l) / l.y, 0.0, 1.0);
	vec3 body = mix(shade_color, body_color, mix(1.0 - darkest, 1.0, lit));
	ALBEDO = mix(body, pip_color, ink);
}
