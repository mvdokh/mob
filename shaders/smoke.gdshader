shader_type spatial;
// One soft puff of smoke on a card that always faces you.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.13, 0.12, 0.12);
instance uniform float luck = 0.0;
instance uniform float fade = 1.0;
instance uniform float low = 0.0;  // 1 just above the fire, 0 at the top.
global uniform vec3 daylight;
global uniform float dark;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float turn = luck * TAU + TIME * 0.06 * (luck - 0.5);
	at.xy += mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lumps = texture(noise, UV * 0.33 + luck * 7.0).r * 0.65 + texture(noise, UV * 0.95 + luck * 3.0).r * 0.35;
	float body = smoothstep(1.0, 0.15, length(p) + (0.55 - lumps) * 0.9);
	ALBEDO = (color * (0.75 + 0.9 * lumps) + vec3(0.05) * (0.5 - p.y)) * mix(daylight, vec3(1.0), 0.25);
	// At night it's pale in the moonlight, and glows above the fire.
	ALBEDO += dark * lumps * (vec3(0.085, 0.100, 0.140) + vec3(1.0, 0.32, 0.07) * pow(low, 3.0) * 1.8);
	ALPHA = body * fade * 0.8;
}
