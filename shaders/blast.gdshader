shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// One rolling cloud of an explosion: white hot, then orange, then smoke that thins out.

uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float age = 0.0;  // 0 when it goes off, 1 when it's gone.
instance uniform float heat = 1.0; // How long it stays on fire. 0 is only smoke.
instance uniform float luck = 0.0;
global uniform vec3 daylight;
varying vec3 spot;

void vertex() {
	vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	at.xy += VERTEX.xy * length(MODEL_MATRIX[1].xyz);
	spot = at.xyz;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// The noise streams outward and curls, so the cloud seems to boil.
	vec2 flow = p * (0.34 - 0.10 * age) + vec2(luck * 7.0, luck * 3.0);
	float big = texture(noise, flow + vec2(0.0, age * 0.10)).r;
	float small = texture(noise, flow * 2.7 - vec2(age * 0.12, 0.0) + big * 0.12).r;
	float lumps = big * 0.62 + small * 0.38;
	float body = (1.0 - r) + (lumps - 0.5) * 1.5;
	float gone = mix(0.10, 0.62, age * age);
	float cover = smoothstep(gone, gone + 0.22, body) * smoothstep(1.0, 0.80, r);
	float hot = clamp(heat * (1.55 - age * 3.6) + (body - 0.55) * 0.9 + (small - 0.5) * 0.9, 0.0, 1.0) * step(0.01, heat);
	vec3 smoke = mix(vec3(0.06, 0.055, 0.05), vec3(0.34, 0.32, 0.30), clamp(lumps * 1.3 - 0.25 - p.y * 0.28, 0.0, 1.0)) * mix(daylight, vec3(1.0), 0.2);
	vec3 fire = mix(vec3(0.75, 0.10, 0.01), vec3(2.6, 1.05, 0.22), smoothstep(0.15, 0.60, hot));
	fire = mix(fire, vec3(4.2, 3.2, 1.7), smoothstep(0.62, 1.0, hot));
	ALBEDO = mix(smoke, fire, smoothstep(0.04, 0.30, hot));
	// Thins out where it meets the ground, instead of being cut off in a line.
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	cover *= smoothstep(0.0, 0.7, spot.z - behind.z / behind.w);
	ALPHA = cover * mix(0.80, 1.0, smoothstep(0.1, 0.4, hot)) * (1.0 - smoothstep(0.62, 1.0, age));
}
