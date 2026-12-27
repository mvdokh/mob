shader_type spatial;
// The sea: you can see the bottom near the shore, and it mirrors the land and the sky.
render_mode cull_back, depth_draw_always;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.04, 0.17, 0.24);
uniform vec3 shallow_color : source_color = vec3(0.30, 0.56, 0.55);
uniform float choppiness = 0.16;
global uniform vec3 daylight;
global uniform float rainfall;
global uniform float windy;

#include "heights.gdshaderinc"

const int STEPS = 26;
const float HAND_REACH = 2.6;  // Whatever is closer than this is in your hands.

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 view_position(vec2 uv, mat4 unproject) {
	vec4 v = unproject * vec4(uv * 2.0 - 1.0, texture(depth_map, uv).r, 1.0);
	return v.xyz / v.w;
}

vec3 to_screen(vec3 view, mat4 projection) {
	vec4 c = projection * vec4(view, 1.0);
	return vec3(c.xy / c.w * 0.5 + 0.5, c.w);
}

// Follows the mirrored view ray across the picture until it meets something. What's off
// screen can't be found this way, so there the sky shows instead. The picture only knows the
// front of things, so anything standing between you and the ray is passed over: otherwise
// the near bank, or the tool in your hand, would show up in the water too.
vec4 mirror(vec3 from, vec3 ray, mat4 projection, mat4 unproject, mat4 to_world, float jitter) {
	float travel = 0.35;
	float before = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float reach = travel * (1.0 + jitter * 0.22);
		vec3 at = from + ray * reach;
		vec3 spot = to_screen(at, projection);
		if (spot.z <= 0.0 || any(lessThan(spot.xy, vec2(0.0))) || any(greaterThan(spot.xy, vec2(1.0)))) {
			break;
		}
		float gap = view_position(spot.xy, unproject).z - at.z;
		if (gap > 0.0 && gap < 1.0 + (reach - before) * 1.6) {
			float near = before;
			float far = reach;
			for (int k = 0; k < 5; k++) {
				float middle = (near + far) * 0.5;
				vec3 p = from + ray * middle;
				spot = to_screen(p, projection);
				if (view_position(spot.xy, unproject).z > p.z) {
					far = middle;
				} else {
					near = middle;
				}
			}
			vec3 found = view_position(spot.xy, unproject);
			vec3 wanted = from + ray * far;
			bool is_there = distance(found, wanted) < 2.0 + far * 0.07;
			bool is_beyond = found.z < from.z - 0.2 && found.z < -HAND_REACH;
			bool is_dry = (to_world * vec4(found, 1.0)).y > place.y - 0.05;
			if (is_there && is_beyond && is_dry) {
				vec2 edge = smoothstep(vec2(0.0), vec2(0.12), spot.xy) * smoothstep(vec2(0.0), vec2(0.12), 1.0 - spot.xy);
				return vec4(textureLod(screen, spot.xy, 1.0).rgb, edge.x * edge.y);
			}
		}
		before = reach;
		travel *= 1.26;
	}
	return vec4(0.0);
}

void fragment() {
	float away = length(VERTEX);
	vec2 ripple = texture(waves, place.xz * 0.035 + TIME * vec2(0.010, 0.006)).xy
			+ texture(waves, place.xz * 0.11 - TIME * vec2(0.013, 0.017)).xy
			+ texture(waves, place.xz * 0.37 + TIME * vec2(-0.03, 0.022)).xy * 0.6 - 1.3;
	vec2 tilt = ripple * choppiness * (0.6 + 0.4 * windy) / (1.0 + away * 0.012);
	if (rainfall > 0.0 && away < 60.0) {  // Drops make it rough.
		vec2 drops = texture(waves, place.xz * 0.9 + TIME * vec2(0.31, -0.27)).xy + texture(waves, place.xz * 1.3 - TIME * vec2(0.29, 0.33)).xy - 1.0;
		tilt += drops * 0.30 * rainfall * smoothstep(60.0, 5.0, away);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(tilt.x, 1.0, tilt.y)), 0.0)).xyz);

	vec3 bottom = view_position(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec2 bent = SCREEN_UV + tilt * 0.35 * clamp(VERTEX.z - bottom.z, 0.0, 1.5) / max(away * 0.35, 1.0);
	vec3 seen = view_position(bent, INV_PROJECTION_MATRIX);
	if (seen.z > VERTEX.z || (INV_VIEW_MATRIX * vec4(seen, 1.0)).y > place.y) {  // That's a bank, not the bottom.
		bent = SCREEN_UV;
		seen = bottom;
	}
	float through = distance(seen, VERTEX);
	float drop = max(0.0, place.y - (INV_VIEW_MATRIX * vec4(bottom, 1.0)).y);
	vec3 below = textureLod(screen, bent, 0.0).rgb * mix(vec3(1.0), shallow_color * 1.5, clamp(through * 0.4, 0.0, 1.0));
	vec3 color = mix(below, deep_color * daylight, 1.0 - exp(-through * 0.20));

	// Foam washes in and out along the shore.
	float wash = texture(noise, place.xz * 0.16 + TIME * 0.012).r;
	float line = drop - 0.07 * sin(TIME * 0.8 + wash * 14.0) - wash * 0.34;
	float lace = smoothstep(0.42, 0.62, texture(noise, place.xz * 1.3 - TIME * 0.02).r * 0.6 + wash * 0.4);
	float foam = smoothstep(0.10, -0.08, line) * smoothstep(0.0, 0.07, drop) * lace;
	if (foam > 0.0) {  // Pools in the marsh are too small for waves.
		float deepest = min(min(height_at(place.xz + vec2(12.0, 0.0)), height_at(place.xz - vec2(12.0, 0.0))),
				min(height_at(place.xz + vec2(0.0, 12.0)), height_at(place.xz - vec2(0.0, 12.0))));
		foam *= smoothstep(0.7, 2.2, place.y - deepest);
	}
	color = mix(color, vec3(0.80, 0.84, 0.85) * daylight, foam * 0.65);

	vec3 ray = reflect(normalize(VERTEX), NORMAL);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	RADIANCE = mirror(VERTEX, ray, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, jitter);
	// The last few centimeters by the shore are clear, so no reflection ever touches the ground.
	float film = smoothstep(0.02, 0.40, drop);
	RADIANCE.a *= film;

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine = (0.02 + 0.98 * pow(1.0 - facing, 5.0)) * film;
	ALBEDO = vec3(0.0);
	SPECULAR = 0.5 * (1.0 - foam) * film;
	ROUGHNESS = 0.05 + foam * 0.5 + clamp(away / 900.0, 0.0, 0.2);
	EMISSION = color * (1.0 - shine);
	ALPHA = smoothstep(0.0, 0.10, drop);  // No edge where the ground meets the water.
}
