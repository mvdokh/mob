// The height of the ground anywhere, read from a picture with one pixel per grid point.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec2 origin;
uniform float cell = 4.0;
uniform float sea = -1000.0;

float height_at(vec2 xz) {
	vec2 g = clamp((xz - origin) / cell, vec2(0.0), vec2(textureSize(heights, 0)) - 1.001);
	ivec2 i = ivec2(g);
	vec2 f = g - vec2(i);
	float b = texelFetch(heights, i + ivec2(1, 0), 0).r;
	float c = texelFetch(heights, i + ivec2(0, 1), 0).r;
	if (f.x + f.y <= 1.0) {
		float a = texelFetch(heights, i, 0).r;
		return a + f.x * (b - a) + f.y * (c - a);
	}
	float d = texelFetch(heights, i + ivec2(1, 1), 0).r;
	return d + (1.0 - f.x) * (c - d) + (1.0 - f.y) * (b - d);
}

vec3 random(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}
