shader_type spatial;
// A thin trail of smoke from a chimney. It all happens here, so it costs the game nothing.
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;

uniform sampler2D puff : repeat_disable, filter_linear_mipmap;
global uniform vec3 daylight;
global uniform float windy;

varying float fade;

void vertex() {
	float luck = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.291)));
	float t = fract(TIME * 0.075 + INSTANCE_CUSTOM.x + luck);
	float turn = INSTANCE_CUSTOM.x * 40.0 + t * 1.6;
	vec2 card = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * mix(0.35, 1.9, pow(t, 0.7));
	vec3 up = vec3(windy * t * t * 3.4 + 0.25 * sin(t * 6.0 + INSTANCE_CUSTOM.x * 20.0), t * 6.5, windy * t * t * 1.5);
	vec3 middle = (MODEL_MATRIX * vec4(up, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(middle, 1.0)).xyz + vec3(card, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
	fade = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.35, 1.0, t));
}

void fragment() {
	ALBEDO = vec3(0.70, 0.69, 0.68) * daylight;
	ALPHA = texture(puff, UV).a * fade * 0.34;
}
