shader_type spatial;
// Leaves and needles: cut out of a small picture, swaying a little, with light coming through.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;

uniform sampler2D leaf : repeat_disable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.24, 0.36, 0.18);
uniform float sway = 0.10;
global uniform float wetness;
global uniform float windy;
uniform sampler2D noise : repeat_enable, filter_linear;

#include "clouds.gdshaderinc"

varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float luck = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float lift = max(0.0, VERTEX.y) * 0.18;
	float wind = sin(TIME * 0.9 + root.x * 0.05 + root.z * 0.04) + 0.5 * sin(TIME * 2.3 + luck * 20.0 + VERTEX.y);
	VERTEX.x += wind * sway * windy * lift * lift;
	VERTEX += NORMAL * 0.03 * windy * sin(TIME * 3.1 + dot(VERTEX, vec3(3.0, 2.0, 4.0)));
	// COLOR.r is darker deep inside the crown.
	tint = color * mix(vec3(0.80, 0.95, 0.80), vec3(1.28, 1.10, 0.86), luck) * COLOR.r * (1.0 - 0.22 * wetness) * under_clouds(root.xz);
}

void fragment() {
	vec4 picture = texture(leaf, UV);
	ALBEDO = tint * picture.rgb;
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf, 0));
	ROUGHNESS = 1.0;
	BACKLIGHT = tint * vec3(0.95, 1.05, 0.45);
}
