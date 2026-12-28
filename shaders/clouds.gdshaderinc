// Shadows of clouds, drifting over the land. Needs a sampler2D called noise.
global uniform float cloud_shadow;

float under_clouds(vec2 xz) {
	float cloud = textureLod(noise, xz * 0.0019 + TIME * vec2(0.0021, 0.0013), 0.0).r;
	return 1.0 - cloud_shadow * smoothstep(0.49, 0.62, cloud);
}
