shader_type canvas_item;
// The island from above. It's worked out for every pixel on the screen, so it's as sharp
// zoomed in as it is zoomed out. Hills are lit from the northwest and throw shadows.

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D soil : filter_linear, repeat_disable;      // What grows there. Alpha is road.
uniform sampler2D seen : filter_linear, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D meadow : repeat_enable, filter_linear_mipmap;
uniform sampler2D cliff_rock : repeat_enable, filter_linear_mipmap;
uniform float seen_scale = 1.0;      // Its patches reach a little past the edge.
uniform float sea = 0.0;
uniform float meters = 1536.0;       // From one side of the island's picture to the other.
uniform vec4 frame;                  // Where that picture is on the screen: corner and size.

varying vec2 spot;

void vertex() {
	spot = VERTEX;
}

// Smooth between the grid points, without the creases of a plain blend.
vec4 smooth_at(sampler2D picture, vec2 at) {
	vec2 count = vec2(textureSize(picture, 0));
	vec2 p = at * count - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (i - 0.5 + w1 / g0 + 0.0) / count;
	vec2 b = (i + 1.5 + w3 / g1 + 0.0) / count;
	return (textureLod(picture, a, 0.0) * g0.x + textureLod(picture, vec2(b.x, a.y), 0.0) * g1.x) * g0.y
			+ (textureLod(picture, vec2(a.x, b.y), 0.0) * g0.x + textureLod(picture, b, 0.0) * g1.x) * g1.y;
}

float height_at(vec2 at) {
	return smooth_at(heights, at).r - sea;
}

void fragment() {
	vec2 at = (spot - frame.xy) / frame.zw;
	vec2 place = at * meters;
	float zoom = frame.z / meters;   // Pixels per meter.
	vec3 paper = vec3(0.045, 0.075, 0.105);
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) {
		COLOR = vec4(0.064, 0.093, 0.124, 1.0);  // Unknown deep water.
	} else {
		float broad = texture(noise, place * 0.004).r;
		float patches = texture(noise, place * 0.021).r;
		float fine = texture(noise, place * 0.11).r;
		float height = height_at(at);

		float gap = max(1.2, 0.8 / zoom) / meters;
		float east = height_at(at + vec2(gap, 0.0));
		float south = height_at(at + vec2(0.0, gap));
		vec3 up = normalize(vec3(height - east, gap * meters, height - south));
		float light = dot(up, normalize(vec3(-0.55, 0.72, -0.55)));

		// Borders wander a little, as they do outside.
		vec2 bent = at + (vec2(patches, texture(noise, place * 0.021 + 0.37).r) - 0.5) * 11.0 / meters;
		vec4 below = smooth_at(soil, bent);
		vec3 land = below.rgb * (0.80 + 0.42 * patches) * mix(vec3(0.94, 1.02, 0.94), vec3(1.09, 1.0, 0.86), smoothstep(0.35, 0.65, broad));
		float grain = texture(meadow, place * 0.085).r;
		land *= mix(1.0, 0.45 + 1.1 * grain, 0.75 * smoothstep(0.4, 2.5, zoom));
		float steep = smoothstep(0.86, 0.70, up.y + (fine - 0.5) * 0.14);
		vec3 stone = vec3(0.47, 0.45, 0.42) * (0.55 + 0.9 * texture(cliff_rock, place * 0.03).r);
		land = mix(land, stone, steep);
		land = mix(land, vec3(0.80, 0.73, 0.56), smoothstep(1.8, 0.7, height + (patches - 0.5) * 1.6) * (1.0 - steep));
		float road = smooth_at(soil, at + (vec2(fine, patches) - 0.5) * 2.5 / meters).a;
		land = mix(land, vec3(0.76, 0.65, 0.46), smoothstep(0.26, 0.44, road) * (1.0 - steep * 0.7));

		float shadow = 0.0;
		for (int i = 1; i <= 9; i++) {
			float far = float(i) * float(i) * 0.9 + 2.0;
			float over = textureLod(heights, at + vec2(-0.707, -0.707) * far / meters, 0.0).r - sea - max(height, 0.0) - far * 0.85;
			shadow = max(shadow, clamp(over / (1.0 + far * 0.10), 0.0, 1.0));
		}
		land *= mix(0.42, 1.34, smoothstep(0.25, 0.98, light)) * (1.0 - 0.48 * shadow);
		// Lines of equal height, for reading the hills up close.
		float steps = height / 4.0;
		float line = 1.0 - smoothstep(0.0, 1.3, abs(fract(steps - 0.5) - 0.5) / max(fwidth(steps), 0.0001));
		land *= 1.0 - 0.13 * line * smoothstep(1.0, 2.4, zoom) * step(1.0, height);

		float deep = max(0.0, -height);
		vec3 water = mix(vec3(0.30, 0.56, 0.58), vec3(0.085, 0.215, 0.32), smoothstep(0.0, 7.0, deep + (patches - 0.5) * 1.5));
		water *= 0.93 + 0.16 * texture(noise, place * vec2(0.05, 0.09) + TIME * 0.006).r;
		float surf = sin(deep * 5.0 - TIME * 0.9 + fine * 5.0) * 0.5 + 0.5;
		water = mix(water, vec3(0.86, 0.93, 0.92), smoothstep(0.75, 0.05, deep) * (0.25 + 0.45 * surf));
		vec3 color = mix(water, land, smoothstep(-0.10, 0.12, height));

		float known = smoothstep(0.30, 0.72, smooth_at(seen, at * seen_scale).r + (patches - 0.5) * 0.42 + (fine - 0.5) * 0.14);
		vec3 dim = mix(paper, vec3(dot(color, vec3(0.3, 0.5, 0.2))) * vec3(0.55, 0.68, 0.85), 0.30);
		color = mix(dim, color, known);
		COLOR = vec4(color, 1.0);
	}
}
