shader_type spatial;
// The glow around a flame in the dark. Mist makes it bigger and stronger.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float dark;
global uniform float mist;
uniform vec3 color : source_color = vec3(1.0, 0.70, 0.40);

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz) * (1.0 + 0.7 * mist);
	vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	at.xyz *= max(0.2, 1.0 - 0.5 * size / max(length(at.xyz), 0.001));  // In front of what it's next to.
	at.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	float middle = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = color;
	ALPHA = pow(middle, 3.0) * dark * (0.24 + 0.20 * mist);
}
