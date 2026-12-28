shader_type spatial;
// Beams of light around whatever stands in front of the sun or the moon. For every pixel it
// walks toward the light and counts how much open sky there is on the way.
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 to_light = vec3(0.0, 1.0, 0.0);
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 0.0;

const int STEPS = 18;

varying flat vec3 light;       // Where it is on the screen, and how squarely you face it.

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
	vec3 view = (VIEW_MATRIX * vec4(to_light, 0.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(view, 0.0);
	light = vec3(clip.xy / max(clip.w, 0.001) * 0.5 + 0.5, smoothstep(0.15, 0.75, -view.z));
}

void fragment() {
	vec2 wide = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 way = light.xy - SCREEN_UV;
	float off = length(way * wide);
	float glow = exp(-off * 2.6) * light.z * strength;
	float open = 0.0;
	if (glow > 0.003) {
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float left = 1.0;
		float total = 0.0;
		for (int i = 0; i < STEPS; i++) {
			vec2 at = SCREEN_UV + way * (float(i) + jitter) / float(STEPS);
			if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) {
				break;
			}
			open += left * step(textureLod(depth_map, at, 0.0).r, 0.0000001);
			total += left;
			left *= 0.96;
		}
		open /= max(total, 1.0);
	}
	ALBEDO = color * open * open * glow;
}
