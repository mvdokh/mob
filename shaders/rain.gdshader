shader_type spatial;
// Falling drops in a box around you. They stay in place in the world as you walk.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform vec3 daylight;
global uniform float dark;
global uniform float rainfall;

const vec3 BOX = vec3(24.0, 14.0, 24.0);
const vec3 FALL = vec3(1.8, -12.5, 1.0);

varying float strength;
varying float near;

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 luck = fract(vec3(id * 0.61803, id * 0.75487, id * 0.56984) + fract(id * id * 0.013) * 0.3);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = mod(luck * BOX + FALL * (0.85 + 0.3 * luck.x) * TIME - eye, BOX) - BOX * 0.5;
	float away = length(at);
	vec3 along = normalize(FALL);
	vec3 side = normalize(cross(along, at));
	float width = max(1.0, away * 0.12);
	vec3 spot = eye + at + along * VERTEX.y + side * VERTEX.x * width;
	strength = smoothstep(1.2, 3.8, away) * smoothstep(12.0, 8.0, away) / width;
	near = smoothstep(9.0, 1.5, away);
	if (fract(id * 0.7548) > rainfall) {
		spot = eye;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot, 1.0);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	ALBEDO = daylight * 0.85 + vec3(0.26, 0.17, 0.10) * dark * near;
	ALPHA = 0.38 * strength * (1.0 - p.x) * (1.0 - p.y * p.y);
}
