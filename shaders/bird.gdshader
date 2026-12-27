shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
// UV.x is how far along the wing a point is. INSTANCE_CUSTOM: phase, speed, drift, size.

uniform vec3 color : source_color = vec3(0.16, 0.17, 0.20);
global uniform vec3 daylight;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.283;
	// A few beats, then a glide.
	float glide = smoothstep(0.2, 0.7, sin(TIME * 0.35 + phase * 3.0));
	float beat = sin(TIME * (6.0 + INSTANCE_CUSTOM.y * 3.0) + phase) * (1.0 - 0.85 * glide);
	VERTEX.y += UV.x * (0.10 + 0.55 * beat) * abs(VERTEX.x);
	VERTEX *= 0.8 + 0.5 * INSTANCE_CUSTOM.w;
	VERTEX += vec3(sin(TIME * 0.5 + phase), 0.6 * sin(TIME * 0.7 + phase * 2.0), cos(TIME * 0.4 + phase)) * INSTANCE_CUSTOM.z;
}

void fragment() {
	ALBEDO = color * daylight;
}
