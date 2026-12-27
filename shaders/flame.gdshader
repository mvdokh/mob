shader_type spatial;
// A licking flame on a card that always faces you.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 outer : source_color = vec3(1.0, 0.28, 0.04);
uniform vec3 inner : source_color = vec3(1.0, 0.75, 0.25);
uniform float seed = 0.0;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float slow = texture(noise, vec2(p.x * 0.10 + seed, p.y * 0.16 - TIME * 0.32)).r - 0.5;
	float fast = texture(noise, vec2(p.x * 0.30 + seed * 2.0, p.y * 0.34 - TIME * 0.75)).r;
	p.x += slow * 1.5 * p.y;
	float width = 0.66 * sqrt(p.y + 0.02) * pow(1.0 - p.y, 0.85) * 2.0;
	float body = 1.0 - abs(p.x) / max(width, 0.001);
	float heat = body * 1.25 - fast * (0.35 + 1.25 * p.y) + 0.28;
	float core = smoothstep(0.35, 0.95, heat);
	ALBEDO = mix(outer * 1.7, inner * 2.6, core);
	ALPHA = smoothstep(0.05, 0.32, heat) * smoothstep(0.0, 0.05, p.y) * 0.95;
}
