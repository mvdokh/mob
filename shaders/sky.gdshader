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
uniform float aurora = 0.0;
uniform float rainbow = 0.0;
uniform float flash = 0.0;           // Lightning, fading out.
uniform vec3 bolt = vec3(0.0);       // Which way it struck, and a number to vary its shape.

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

// The Milky Way: a wide band of faint light with dark lanes and many small stars.
vec3 galaxy(vec3 dir) {
	const vec3 axis = vec3(0.48, 0.42, 0.77);
	float off = dot(dir, axis);
	float along = atan(dot(dir, vec3(-0.85, 0.0, 0.53)), dot(dir, vec3(0.22, -0.91, 0.36)));
	float band = exp(-off * off * 22.0);
	if (band < 0.02) {
		return vec3(0.0);
	}
	vec2 uv = vec2(along * 0.32, off * 0.9);
	float dust = texture(noise, uv * 0.9).r;
	float fine = texture(noise, uv * 3.7 + 0.4).r;
	float lane = smoothstep(0.10, 0.0, abs(off + (dust - 0.5) * 0.28)) * smoothstep(0.35, 0.65, fine * 0.5 + dust * 0.5);
	float glow = band * (0.35 + 0.9 * dust) * (0.55 + 0.7 * fine) * (1.0 - 0.75 * lane);
	vec3 p = dir * 260.0;
	vec3 luck = random(floor(p) + 40.0);
	float speck = step(0.975, luck.x) * smoothstep(0.30, 0.0, length(fract(p) - 0.5)) * luck.y;
	return mix(vec3(0.20, 0.25, 0.42), vec3(0.42, 0.33, 0.36), smoothstep(0.1, 0.0, abs(off))) * glow * 0.42 + vec3(0.8, 0.85, 1.0) * speck * band * 0.9;
}

// Curtains of light, sampled at a number of heights and added up.
vec3 northern_lights(vec3 dir, float grain) {
	vec3 sum = vec3(0.0);
	const int LAYERS = 20;
	for (int i = 0; i < LAYERS; i++) {
		float h = (float(i) + 0.2 + 0.6 * grain) / float(LAYERS);
		vec2 p = dir.xz * (0.9 + h * 0.62) / (dir.y * 1.5 + 0.28);
		float bend = texture(noise, p * 0.045 + vec2(TIME * 0.0011, 0.0)).r;
		float field = texture(noise, vec2(p.x * 0.05 + bend * 0.55, p.y * 0.075 - TIME * 0.0009)).r;
		float curtain = clamp(1.0 - abs(field - 0.5) * 14.0, 0.0, 1.0);
		float rays = 0.45 + 0.9 * texture(noise, vec2(p.x + p.y * 0.4, bend) * 0.55 + TIME * 0.004).r;
		vec3 tint = mix(vec3(0.08, 1.0, 0.48), vec3(0.50, 0.18, 0.95), smoothstep(0.12, 0.75, h));
		sum += tint * curtain * curtain * rays * exp(-h * 2.4) * smoothstep(0.0, 0.10, h);
	}
	return sum / float(LAYERS) * 3.2 * smoothstep(0.05, 0.24, dir.y);
}

// Every few seconds, a streak from a random place in a random direction.
vec3 shooting_star(vec3 dir) {
	const float EVERY = 6.5;
	float slot = floor(TIME / EVERY);
	vec3 luck = random(vec3(slot * 7.13, slot * 3.71, 11.0));
	float t = (TIME - slot * EVERY - luck.x * 4.0) / 0.75;
	if (t < 0.0 || t > 1.0) {
		return vec3(0.0);
	}
	float around = luck.y * 6.283;
	vec3 from = normalize(vec3(cos(around), 0.55 + luck.z * 0.6, sin(around)));
	vec3 way = normalize(cross(from, normalize(vec3(luck.z - 0.5, 0.25, luck.x - 0.5))));
	way = way.y > 0.0 ? -way : way;
	float along = dot(dir, way) - t * 0.42;
	float beside = length(dir - from * dot(dir, from) - way * dot(dir, way));
	float trail = smoothstep(-0.20, 0.0, along) * step(along, 0.0) * step(0.0, dot(dir, from));
	return vec3(0.85, 0.93, 1.0) * trail * trail * smoothstep(0.0035, 0.0, beside) * sin(3.1416 * t) * 2.2;
}

// Red outside, violet inside, and a fainter second bow in the other order.
vec3 bow(vec3 dir) {
	float angle = degrees(acos(clamp(dot(dir, -to_sun), -1.0, 1.0)));
	float t = (angle - 39.6) / 3.0;
	vec3 first = clamp(vec3(1.2 - abs(t - 0.95) * 3.2, 1.2 - abs(t - 0.55) * 3.2, 1.2 - abs(t - 0.20) * 3.4), 0.0, 1.0);
	first.r += 0.45 * smoothstep(0.22, 0.0, abs(t - 0.02));
	float u = (54.0 - angle) / 4.4;
	vec3 second = clamp(vec3(1.2 - abs(u - 0.95) * 3.2, 1.2 - abs(u - 0.55) * 3.2, 1.2 - abs(u - 0.20) * 3.4), 0.0, 1.0);
	return first * 0.34 + second * 0.10 + vec3(0.05) * smoothstep(39.6, 30.0, angle) * step(20.0, angle);
}

float strike(vec3 dir) {
	vec2 way = normalize(bolt.xz);
	vec2 look = normalize(dir.xz + vec2(0.0001));
	if (dot(way, look) < 0.8 || dir.y < 0.0) {
		return 0.0;
	}
	float x = look.x * way.y - look.y * way.x;
	float y = dir.y / length(dir.xz);
	float jag = (texture(noise, vec2(bolt.y, y * 0.55)).r - 0.5) * 0.34 + (texture(noise, vec2(bolt.y + 0.3, y * 2.6)).r - 0.5) * 0.09;
	float fork = jag + (0.42 - y) * 0.30 * (bolt.y > 0.5 ? 1.0 : -1.0) + (texture(noise, vec2(bolt.y + 0.7, y * 1.9)).r - 0.5) * 0.12;
	float line = 0.0011 / (abs(x - jag) + 0.0006) * smoothstep(0.75, 0.45, y);
	line += 0.0005 / (abs(x - fork) + 0.0006) * smoothstep(0.42, 0.38, y) * smoothstep(0.10, 0.22, y);
	return min(line, 3.0);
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
		cloud += vec3(0.55, 0.62, 0.85) * flash * (0.35 + 1.3 * smoothstep(0.2, 1.0, dot(flat_dir, normalize(bolt.xz + vec2(0.0001))))) * here;
		color = mix(color, cloud, cover * 0.92);
	}
	if (rainbow > 0.0 && EYEDIR.y > -0.02) {
		color += bow(EYEDIR) * rainbow * (1.0 - 0.5 * cover);
	}
	if (AT_CUBEMAP_PASS) {
		color += vec3(0.01, 0.10, 0.05) * aurora * night * smoothstep(0.0, 0.5, EYEDIR.y);
	}
	if (!AT_CUBEMAP_PASS) {
		float clear = (1.0 - cover) * (1.0 - overcast) * (1.0 - mistiness);
		color += sun_color * smoothstep(0.99955, 0.9998, toward) * 6.0 * clear * smoothstep(-0.02, 0.0, EYEDIR.y);
		if (night > 0.0 && EYEDIR.y > 0.0) {
			float seen = night * clear * smoothstep(0.0, 0.25, EYEDIR.y);
			if (seen > 0.01) {
				color += (stars(EYEDIR) + galaxy(EYEDIR) + shooting_star(EYEDIR)) * seen;
			}
			if (aurora > 0.01 && EYEDIR.y > 0.05) {
				float grain = random(vec3(SCREEN_UV * 1500.0, 3.0)).x;
				color += northern_lights(EYEDIR, grain) * aurora * night * (1.0 - 0.8 * cover) * (1.0 - overcast) * (1.0 - mistiness);
			}
			float disc = smoothstep(0.99840, 0.99858, moonward);
			vec3 x = normalize(cross(to_moon, vec3(0.0, 1.0, 0.0)));
			vec2 face = vec2(dot(EYEDIR, x), dot(EYEDIR, cross(x, to_moon)));
			float seas = texture(noise, face * 2.6 + 0.37).r;
			color = mix(color, vec3(0.92, 0.94, 1.0) * mix(0.55, 1.15, smoothstep(0.35, 0.6, seas)), disc * night * clear);
		}
	}
	if (flash > 0.0 && !AT_CUBEMAP_PASS) {
		color += vec3(0.80, 0.86, 1.0) * strike(EYEDIR) * smoothstep(0.15, 0.4, flash) * 1.6;
	}
	// Mist hides the sky, thickest near the ground.
	color = mix(color, haze, mistiness * (1.0 - 0.45 * smoothstep(0.05, 0.9, EYEDIR.y)));
	COLOR = color;
}
