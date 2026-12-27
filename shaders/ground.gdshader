shader_type spatial;
// Soil and grass from the land's colors, rock where it's steep, and sand by the sea.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 rock : source_color = vec3(0.42, 0.40, 0.38);
uniform vec3 sand : source_color = vec3(0.76, 0.69, 0.53);
uniform float sea = -1000.0;
global uniform float wetness;
global uniform float rainfall;

varying vec3 place;
varying vec3 up;

void vertex() {
	place = VERTEX;
	up = NORMAL;
}

void fragment() {
	float broad = texture(noise, place.xz * 0.013).r;
	float patches = texture(noise, place.xz * 0.075).r;
	float fine = texture(noise, place.xz * 0.6).r;
	float steep = smoothstep(0.86, 0.76, up.y + (patches - 0.5) * 0.18);

	vec3 soil = COLOR.rgb * (0.62 + 0.42 * patches + 0.34 * fine);
	soil = mix(soil, soil * vec3(1.14, 1.04, 0.74), smoothstep(0.45, 0.70, broad) * 0.7);
	float height = place.y - sea;
	float beach = smoothstep(1.7, 0.8, height + (patches - 0.5) * 1.3) * (1.0 - steep) * COLOR.a;
	float wet = smoothstep(0.55, 0.05, height + (fine - 0.5) * 0.2);
	vec3 color = mix(soil, sand * (0.78 + 0.34 * fine), beach);
	vec2 tilt = (texture(bumps, place.xz * 0.30).xy * 2.0 - 1.0) * 0.32 * (1.0 - beach * 0.6);

	// Rock shows bands and cracks, projected from the side so cliffs don't smear. Most
	// ground is flat, and skips this.
	vec4 slide = vec4(dFdx(place.xz), dFdy(place.xz));
	vec2 climb = vec2(dFdx(place.y), dFdy(place.y));
	if (steep > 0.01) {
		bool east = abs(up.x) > abs(up.z);
		vec2 wall = vec2(east ? place.z : place.x, place.y);
		vec2 dx = vec2(east ? slide.y : slide.x, climb.x);
		vec2 dy = vec2(east ? slide.w : slide.z, climb.y);
		if (up.y + (fine - 0.5) * 0.25 > 0.66) {  // A bank, better seen from above.
			wall = place.xz;
			dx = slide.xy;
			dy = slide.zw;
		}
		float stone = textureGrad(noise, wall * vec2(0.06, 0.17), dx * vec2(0.06, 0.17), dy * vec2(0.06, 0.17)).r;
		float grit = textureGrad(noise, wall * 0.5, dx * 0.5, dy * 0.5).r;
		float crack = textureGrad(noise, wall * vec2(0.21, 0.05), dx * vec2(0.21, 0.05), dy * vec2(0.21, 0.05)).r;
		vec3 cliff = rock * (0.30 + 0.85 * stone + 0.50 * grit) * mix(0.62, 1.0, smoothstep(0.30, 0.46, crack));
		cliff = mix(cliff, cliff * vec3(1.16, 1.02, 0.84), smoothstep(0.4, 0.7, broad));
		color = mix(color, cliff, steep);
		tilt = mix(tilt, (textureGrad(bumps, wall * 0.20, dx * 0.20, dy * 0.20).xy * 2.0 - 1.0) * 1.1, steep);
	}
	// Rain darkens the soil, and fills the hollows with puddles that mirror the sky.
	float soaked = max(wet, wetness * 0.75);
	float puddle = 0.0;
	if (wetness > 0.0) {
		float hollow = texture(noise, place.xz * 0.045 + 0.31).r * 0.8 + patches * 0.2;
		puddle = smoothstep(0.0, 0.05, hollow - mix(0.80, 0.572, wetness)) * smoothstep(0.975, 0.992, up.y) * (1.0 - beach);
		vec2 rings = texture(bumps, place.xz * 0.8 + TIME * vec2(0.4, -0.3)).xy + texture(bumps, place.xz * 1.1 - TIME * vec2(0.3, 0.5)).xy - 1.0;
		tilt = mix(tilt, rings * 0.12 * rainfall, puddle);
	}
	ALBEDO = color * mix(1.0, 0.55, soaked) * (1.0 - 0.72 * puddle);
	ROUGHNESS = mix(mix(mix(0.96, 0.82, steep), 0.42, soaked), 0.04, puddle);
	SPECULAR = 0.3 + 0.2 * max(puddle, soaked * 0.5);

	vec3 n = normalize(up);
	vec3 along = normalize(cross(n, vec3(0.0, 0.0, 1.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + along * tilt.x + cross(n, along) * tilt.y), 0.0)).xyz);
}
