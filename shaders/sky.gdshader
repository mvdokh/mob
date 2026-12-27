shader_type sky;
// Day, sunset and night. The colors come from weather.gd; this draws the sun, the moon,
// the stars and the clouds drifting on the wind.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 zenith : source_color = vec3(0.16, 0.36, 0.68);
uniform vec3 horizon : source_color = vec3(0.66, 0.77, 0.86);
uniform vec3 away : source_color = vec3(0.66, 0.77, 0.86);
uniform vec3 haze : source_color = vec3(0.64, 0.74, 0.83);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_dark : source_color = vec3(0.60, 0.67, 0.76);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 to_sun = vec3(0.4, 0.7, 0.6);
uniform vec3 to_moon = vec3(-0.4, -0.7, -0.6);
uniform float night = 0.0;
uniform float overcast = 0.0;
uniform float mistiness = 0.0;

float clouds(vec2 uv, float drift) {
	float big = texture(noise, uv + drift).r;
	float small = texture(noise, uv * 3.1 - drift * 1.7).r;
	return big * 0.68 + small * 0.32;
}

vec3 random(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

vec3 stars(vec3 dir) {
	vec3 p = dir * 120.0;
	vec3 luck = random(floor(p) + 200.0);
	if (luck.x < 0.985) {
		return vec3(0.0);
	}
	float off = length(fract(p) - 0.3 - 0.4 * luck.yzx);
	float twinkle = 0.75 + 0.25 * sin(TIME * (1.0 + 3.0 * luck.y) + luck.z * 50.0);
	return mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.88, 0.72), luck.y) * smoothstep(0.24, 0.02, off) * (0.15 + luck.z * luck.z * 1.3) * twinkle;
}

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	float toward = max(dot(EYEDIR, to_sun), 0.0);
	// The horizon is warm where the sun goes down, and cool behind your back.
	vec2 flat_dir = normalize(EYEDIR.xz + vec2(0.0001));
	float side = 0.5 + 0.5 * dot(flat_dir, normalize(to_sun.xz));
	vec3 low = mix(away, horizon, side * side);
	vec3 color = mix(low, zenith, pow(up, mix(0.55, 0.42, side * 0.5)));
	float open = 1.0 - overcast * 0.85;
	color += sun_color * (pow(toward, 6.0) * 0.07 + pow(toward, 90.0) * 0.18) * open;

	float moonward = max(dot(EYEDIR, to_moon), 0.0);
	color += vec3(0.25, 0.33, 0.52) * night * (pow(moonward, 9.0) * 0.05 + pow(moonward, 160.0) * 0.16) * open;

	float cover = 0.0;
	if (EYEDIR.y > 0.0) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.14) * 0.16;
		float drift = TIME * (0.0012 + 0.0010 * overcast);
		float here = clouds(uv, drift);
		vec3 lamp = night > 0.5 ? to_moon : to_sun;
		float sunward = clouds(uv + lamp.xz * 0.035, drift);
		cover = smoothstep(0.50 - 0.34 * overcast, 0.68 - 0.24 * overcast, here) * smoothstep(0.0, 0.16, EYEDIR.y);
		float lit = clamp(0.62 + (here - sunward) * 4.0 - (here - 0.6) * 0.9 - overcast * 0.25, 0.0, 1.0);
		vec3 cloud = mix(cloud_dark, cloud_light, lit) + sun_color * pow(toward, 12.0) * 0.12 * open;
		cloud += vec3(0.25, 0.33, 0.52) * night * pow(moonward, 24.0) * 0.18 * open;
		color = mix(color, cloud, cover * 0.92);
	}
	if (!AT_CUBEMAP_PASS) {
		float clear = (1.0 - cover) * (1.0 - overcast) * (1.0 - mistiness);
		color += sun_color * smoothstep(0.99955, 0.9998, toward) * 6.0 * clear * smoothstep(-0.02, 0.0, EYEDIR.y);
		if (night > 0.0 && EYEDIR.y > 0.0) {
			color += stars(EYEDIR) * night * clear * smoothstep(0.0, 0.25, EYEDIR.y);
			float disc = smoothstep(0.99935, 0.99950, moonward);
			vec3 x = normalize(cross(to_moon, vec3(0.0, 1.0, 0.0)));
			vec2 face = vec2(dot(EYEDIR, x), dot(EYEDIR, cross(x, to_moon)));
			float seas = texture(noise, face * 4.0 + 0.37).r;
			color = mix(color, vec3(0.92, 0.94, 1.0) * mix(0.55, 1.15, smoothstep(0.35, 0.6, seas)), disc * night * clear);
		}
	}
	// Mist hides the sky, thickest near the ground.
	color = mix(color, haze, mistiness * (1.0 - 0.45 * smoothstep(0.05, 0.9, EYEDIR.y)));
	COLOR = color;
}
