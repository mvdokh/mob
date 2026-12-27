shader_type spatial;
// Drops bursting on the ground and the water near you.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform vec3 daylight;
global uniform float dark;
global uniform float rainfall;

#include "heights.gdshaderinc"

const float WIDE = 18.0;

varying float age;
varying float near;

void vertex() {
	float id = float(INSTANCE_ID);
	float beat = TIME * 3.2 + fract(id * 0.61803);
	age = fract(beat);
	vec3 luck = random(vec2(id, floor(beat) * 1.7));
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 spot = mod(luck.xy * WIDE - eye.xz, vec2(WIDE)) - WIDE * 0.5 + eye.xz;
	vec3 at = vec3(spot.x, max(height_at(spot), sea) + 0.01, spot.y);
	float size = mix(0.4, 1.0, age) * (0.5 + 0.5 * luck.z);
	at += INV_VIEW_MATRIX[0].xyz * VERTEX.x * size + vec3(0.0, (VERTEX.y + 0.035) * size, 0.0);
	near = smoothstep(9.0, 4.0, distance(at, eye));
	if (luck.z > rainfall) {
		at = eye;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	vec2 p = vec2(abs(UV.x * 2.0 - 1.0), 1.0 - UV.y);
	float crown = smoothstep(0.28, 0.0, abs(p.x - 0.15 - p.y * 0.7)) * smoothstep(1.0, 0.3, p.y);
	ALBEDO = daylight * 0.95 + vec3(0.35, 0.20, 0.09) * dark * near;
	ALPHA = crown * (1.0 - age) * near * 0.40;
}
