shader_type spatial;
// Tufts of grass around you. They're laid out on a grid that moves along with you, and
// each one looks up the ground's height and color, so the whole land is covered for free.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D colors : source_color, filter_linear, repeat_disable;
uniform sampler2D cleared : filter_linear, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float reach = 34.0;

global uniform float wetness;
global uniform float windy;

#include "heights.gdshaderinc"
#include "clouds.gdshaderinc"

varying vec3 tint;
varying float tip;

void vertex() {
	vec2 spot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	vec3 luck = random(floor(spot * 10.0 + 0.5));
	spot += (luck.xy - 0.5) * 0.7;
	vec2 span = vec2(textureSize(heights, 0)) * cell;
	vec2 uv = (spot - origin + cell * 0.5) / span;
	vec4 ground = texture(colors, uv);
	float height = height_at(spot);
	float slope = length(vec2(height_at(spot + vec2(1.0, 0.0)) - height, height_at(spot + vec2(0.0, 1.0)) - height));
	float patches = textureLod(noise, spot * 0.05, 0.0).r;

	float size = ground.a * (1.0 - texture(cleared, uv).r);
	size *= smoothstep(0.75, 0.5, slope) * smoothstep(1.5, 2.3, height - sea);
	size *= mix(0.45, 1.0, smoothstep(0.30, 0.60, patches + luck.z * 0.2));
	size *= smoothstep(reach, reach * 0.6, distance(spot, CAMERA_POSITION_WORLD.xz));
	size = size < 0.12 ? 0.0 : size * (0.65 + 0.7 * luck.x);

	float turn = luck.y * TAU;
	tip = UV.y;
	vec3 blade = VERTEX * size;
	blade.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * blade.xz;
	float gust = textureLod(noise, spot * 0.02 + TIME * vec2(0.05, 0.03), 0.0).r - 0.4;
	blade.xz += vec2(0.8, 0.5) * tip * tip * size * windy * (gust * 0.42 + 0.03 * sin(TIME * 3.0 + luck.x * 20.0));
	VERTEX = vec3(spot.x + blade.x, height + blade.y - 0.02, spot.y + blade.z) - MODEL_MATRIX[3].xyz;
	NORMAL = normalize(vec3(blade.x * 0.6, 1.0, blade.z * 0.6));

	tint = ground.rgb * mix(0.60, 1.12, tip) * (0.82 + 0.36 * luck.z);
	tint = mix(tint, tint * vec3(1.25, 1.08, 0.66), smoothstep(0.5, 0.8, patches) * 0.6);
	tint *= (1.0 - 0.28 * wetness) * under_clouds(spot);
	if (luck.z > 0.985 && tip > 0.9 && ground.a > 0.75) {
		tint = luck.x > 0.5 ? vec3(0.9, 0.85, 0.75) : vec3(0.85, 0.6, 0.12);
	}
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	BACKLIGHT = tint * 0.55;  // Blades light up when the sun is behind them.
}
