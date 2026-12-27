shader_type spatial;
// A window or a doorway: dark by day, lit from inside at night.

global uniform float dark;
uniform vec3 color : source_color = vec3(1.0, 0.56, 0.20);
uniform float glow = 1.6;

void fragment() {
	ALBEDO = vec3(0.05, 0.04, 0.035);
	ROUGHNESS = 0.8;
	float flicker = 0.92 + 0.08 * sin(TIME * 7.0 + MODEL_MATRIX[3].x * 3.0) * sin(TIME * 4.3 + MODEL_MATRIX[3].z);
	EMISSION = color * glow * smoothstep(0.35, 0.75, dark) * flicker * (1.15 - 0.5 * length(UV - 0.5));
}
