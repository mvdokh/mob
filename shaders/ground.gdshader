shader_type spatial;
// Grass, forest floor, trodden earth, sand and rock, colored by the land. The close-up
// pictures come from tools/make_textures.py: red is brightness, green is how dry the color
// is, and blue is height, which makes the bumps and decides what lies on top at the seams.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D meadow : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D forest : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D beach_sand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_rock : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 rock : source_color = vec3(0.42, 0.40, 0.38);
uniform vec3 sand : source_color = vec3(0.76, 0.69, 0.53);
uniform float sea = -1000.0;
global uniform float wetness;
global uniform float rainfall;

#include "clouds.gdshaderinc"

const float CLOSE = 0.42;         // Tiles per meter by your feet,
const float FAR = 0.085;          // and farther off, where the small ones would blur away.
const float BUMPY = 20.0;         // Bumps are only worked out this near.

varying vec3 place;
varying vec3 up;

void vertex() {
	place = VERTEX;
	up = NORMAL;
}

vec3 look(sampler2D picture, vec2 at, vec4 slide, float farness) {
	vec3 result = vec3(0.0);
	if (farness < 0.99) {
		result = textureGrad(picture, at * CLOSE, slide.xy * CLOSE, slide.zw * CLOSE).rgb * (1.0 - farness);
	}
	if (farness > 0.01) {
		vec2 turned = vec2(at.x * 0.83 - at.y * 0.56, at.x * 0.56 + at.y * 0.83) * FAR;
		result += textureGrad(picture, turned, slide.xy * FAR, slide.zw * FAR).rgb * farness;
	}
	return result;
}

// Mixes the kinds of ground. The highest one shows at a seam, so blades poke through sand.
vec3 ground(vec2 at, vec4 slide, float farness, vec4 share) {
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 4; i++) {
		if (share[i] < 0.05) {
			continue;
		}
		vec3 here = i == 0 ? look(meadow, at, slide, farness) : i == 1 ? look(forest, at, slide, farness)
				: i == 2 ? look(earth, at, slide, farness) : look(beach_sand, at, slide, farness);
		float weight = pow(share[i], 1.6) * (0.08 + here.b * here.b);
		sum += here * weight;
		total += weight;
	}
	return sum / max(total, 0.0001);
}

void fragment() {
	float broad = texture(noise, place.xz * 0.013).r;
	float patches = texture(noise, place.xz * 0.075).r;
	float fine = texture(noise, place.xz * 0.6).r;
	float steep = smoothstep(0.86, 0.76, up.y + (patches - 0.5) * 0.18);
	float away = length(VERTEX);
	float farness = smoothstep(8.0, 22.0, away);
	vec4 slide = vec4(dFdx(place.xz), dFdy(place.xz));

	float height = place.y - sea;
	float beach = smoothstep(1.7, 0.8, height + (patches - 0.5) * 1.3) * COLOR.a;
	// Bare earth shows through where the noise says so, and along paths.
	float bare = clamp(UV.y + smoothstep(0.62, 0.76, patches) * 0.45, 0.0, 1.0);
	vec4 share = vec4(max(0.0, 1.0 - UV.x), UV.x, 0.0, 0.0) * (1.0 - bare);
	share.z = bare;
	share = mix(share, vec4(0.0, 0.0, 0.0, 1.0), beach);
	vec3 detail = ground(place.xz, slide, farness, share);

	vec3 soil = COLOR.rgb * (0.76 + 0.40 * patches);
	soil = mix(soil, soil * vec3(1.14, 1.04, 0.74), smoothstep(0.45, 0.70, broad) * 0.7);
	soil *= mix(vec3(0.66, 0.90, 0.68), vec3(1.10, 0.94, 0.66), detail.g);
	soil = mix(soil, vec3(0.17, 0.105, 0.055), share.y * smoothstep(0.38, 0.85, detail.g) * 0.85);  // Fallen leaves.
	soil = mix(soil, vec3(0.26, 0.19, 0.12), clamp(bare - UV.y, 0.0, 1.0) * 0.6);
	vec3 color = mix(soil, sand * mix(vec3(0.92, 0.96, 1.04), vec3(1.05, 1.0, 0.92), detail.g), beach);
	color *= 0.12 + 1.84 * detail.r;
	vec2 tilt = vec2(0.0);
	float near = 1.0 - smoothstep(BUMPY * 0.5, BUMPY, away);
	if (near > 0.0 && steep < 0.98) {
		float gap = 0.006;
		float east = ground(place.xz + vec2(gap, 0.0), slide, farness, share).b;
		float south = ground(place.xz + vec2(0.0, gap), slide, farness, share).b;
		tilt = (vec2(east, south) - detail.b) * near * -2.4;
	}

	// Rock shows bands and cracks, projected from the side so cliffs don't smear. Most
	// ground is flat, and skips this.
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
		vec3 close = textureGrad(cliff_rock, wall * 0.30, dx * 0.30, dy * 0.30).rgb;
		vec3 large = textureGrad(cliff_rock, wall.yx * 0.071 + 0.3, dx.yx * 0.071, dy.yx * 0.071).rgb;
		vec3 cliff = rock * (0.42 + 0.95 * stone) * (0.30 + 1.40 * mix(close.r, large.r, 0.35 + 0.45 * farness));
		cliff = mix(cliff, cliff * vec3(1.16, 1.02, 0.84), smoothstep(0.3, 0.7, mix(broad, close.g, 0.4)));
		float cover = clamp(steep * 1.5 - 0.25 + (close.b - detail.b) * 0.5, 0.0, 1.0) * smoothstep(0.0, 0.2, steep);
		color = mix(color, cliff, cover);
		float gap = 0.012;
		vec2 slope = vec2(textureGrad(cliff_rock, (wall + vec2(gap, 0.0)) * 0.30, dx * 0.30, dy * 0.30).b,
				textureGrad(cliff_rock, (wall + vec2(0.0, gap)) * 0.30, dx * 0.30, dy * 0.30).b) - close.b;
		tilt = mix(tilt, slope * -3.4 * (1.0 - 0.7 * farness) + (textureGrad(bumps, wall * 0.11, dx * 0.11, dy * 0.11).xy * 2.0 - 1.0) * 0.8, cover);
	}
	// Rain darkens the soil, and fills the hollows with puddles that mirror the sky.
	float wet = smoothstep(0.55, 0.05, height + (fine - 0.5) * 0.2);
	float soaked = max(wet, wetness * 0.75);
	float puddle = 0.0;
	if (wetness > 0.0) {
		float hollow = texture(noise, place.xz * 0.045 + 0.31).r * 0.8 + patches * 0.2 + (0.4 - detail.b) * 0.05 * near;
		puddle = smoothstep(0.0, 0.05, hollow - mix(0.80, 0.572, wetness)) * smoothstep(0.975, 0.992, up.y) * (1.0 - beach);
		vec2 rings = texture(bumps, place.xz * 0.8 + TIME * vec2(0.4, -0.3)).xy + texture(bumps, place.xz * 1.1 - TIME * vec2(0.3, 0.5)).xy - 1.0;
		tilt = mix(tilt, rings * 0.12 * rainfall, puddle);
	}
	ALBEDO = color * mix(1.0, 0.55, soaked) * (1.0 - 0.72 * puddle) * under_clouds(place.xz);
	ROUGHNESS = mix(mix(mix(0.96, 0.82, steep), 0.42, soaked), 0.04, puddle);
	SPECULAR = 0.3 + 0.2 * max(puddle, soaked * 0.5);

	vec3 n = normalize(up);
	vec3 along = normalize(cross(n, vec3(0.0, 0.0, 1.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + along * tilt.x + cross(n, along) * tilt.y), 0.0)).xyz);
}
