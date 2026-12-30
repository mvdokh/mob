// Faces, clothes, armor and whatever people carry, up close. Everything on a piece is painted
// by its points, so it's drawn in one go: COLOR is the paint, with how much weave shows in its
// alpha, UV says what takes the color of the tunic and what glows, and UV2 is how rough and
// how metallic it is.

uniform sampler2D weave : hint_default_black, filter_linear_mipmap, repeat_enable;
#ifdef TUNIC
instance uniform vec3 tunic : source_color = vec3(1.0);
instance uniform vec3 flash : source_color = vec3(0.0);
#endif

varying vec3 paint;
varying float woven;
varying vec2 thread;

void vertex() {
	paint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
#ifdef TUNIC
	paint *= mix(vec3(1.0), tunic, UV.x);
#endif
	woven = COLOR.a;
	vec3 side = abs(NORMAL);
	thread = (side.y > max(side.x, side.z) ? VERTEX.xz : side.x > side.z ? VERTEX.zy : VERTEX.xy) * 5.0;
}

void fragment() {
	vec2 bump = texture(weave, thread).rg - 0.5;
	ALBEDO = paint * (1.0 + (bump.x + bump.y) * 0.9 * woven) * (1.0 - UV.y);
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	EMISSION = paint * UV.y * 1.6;
#ifdef TUNIC
	EMISSION += flash * UV.x;
#endif
}
