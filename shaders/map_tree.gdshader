shader_type canvas_item;
// One tree on the map: a round crown, lit from the northwest, over its own shadow.

uniform sampler2D seen : filter_linear, repeat_disable;
uniform float seen_scale = 1.0;
varying float known;
varying float shade;

void vertex() {
	known = textureLod(seen, INSTANCE_CUSTOM.xy * seen_scale, 0.0).r;
	shade = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float crown = length(p + 0.14) / 0.72;
	float under = length(p - 0.16) / 0.74;
	vec3 green = mix(vec3(0.13, 0.24, 0.10), vec3(0.24, 0.36, 0.13), shade);
	green *= 0.72 + 0.75 * clamp(dot(p + 0.14, vec2(-0.7)) + 0.35, 0.0, 1.0);
	float top = 1.0 - smoothstep(0.86, 1.0, crown);
	float dark = (1.0 - smoothstep(0.6, 1.0, under)) * 0.42;
	COLOR = vec4(mix(vec3(0.02, 0.04, 0.03), green, top), max(top, dark) * smoothstep(0.45, 0.8, known));
}
