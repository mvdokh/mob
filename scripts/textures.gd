class_name Textures
## The few pictures everything is textured with, made in code and shared by all materials.
## Without a screen, as in tests, there's nothing to draw them on, so they stay empty.

const SIZE := 512

static var _made := {}


## Soft, cloudy grays that repeat without a seam.
static func noise() -> Texture2D:
	return _shared("noise", func() -> Texture2D: return _noise(0.012, 5, false, 0.0))


## Small bumps for soil, stone and wood.
static func bumps() -> Texture2D:
	return _shared("bumps", func() -> Texture2D: return _noise(0.03, 5, true, 7.0))


## Rounder bumps, for the sea.
static func waves() -> Texture2D:
	return _shared("waves", func() -> Texture2D: return _noise(0.018, 3, true, 9.0))


## Light gray grain, to multiply a plain color with.
static func grain() -> Texture2D:
	return _shared("grain", func() -> Texture2D:
		var texture := _noise(0.03, 4, false, 0.0)
		texture.color_ramp = Gradient.new()
		texture.color_ramp.set_color(0, Color(0.62, 0.62, 0.62))
		texture.color_ramp.set_color(1, Color(1.18, 1.18, 1.18))
		return texture)


## A cluster of small leaves with gaps between them.
static func leaf() -> Texture2D:
	return _shared("leaf", _draw_leaves)


## A fir branch: a twig with needles on both sides, widest near the trunk.
static func needles() -> Texture2D:
	return _shared("needles", _draw_needles)


## A soft round cloud.
static func puff() -> Texture2D:
	return _shared("puff", func() -> Texture2D:
		var texture := GradientTexture2D.new()
		texture.gradient = Gradient.new()
		texture.gradient.set_color(0, Color.WHITE)
		texture.gradient.set_color(1, Color(1, 1, 1, 0))
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		return texture)


static func _shared(key: String, make: Callable) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


static func _noise(frequency: float, octaves: int, normals: bool, strength: float) -> NoiseTexture2D:
	var source := FastNoiseLite.new()
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.seed = 7
	source.frequency = frequency
	source.fractal_octaves = octaves
	var texture := NoiseTexture2D.new()
	texture.width = SIZE
	texture.height = SIZE
	texture.seamless = true
	texture.seamless_blend_skirt = 0.3
	texture.generate_mipmaps = true
	texture.as_normal_map = normals
	if normals:
		texture.bump_strength = strength
	texture.noise = source
	return texture


static func _draw_leaves() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.85, 0.75, 0.0))
	for i in 74:
		var out := sqrt(rng.randf()) * 52.0
		var angle := rng.randf() * TAU
		var at := Vector2(64, 64) + Vector2.from_angle(angle) * out
		_stamp_leaf(image, at, angle + rng.randf_range(-0.9, 0.9), rng.randf_range(8.0, 12.0), rng.randf_range(3.4, 5.0), rng.randf_range(0.62, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _draw_needles() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.75, 0.85, 0.75, 0.0))
	for i in 150:
		var along := i / 150.0
		var length := lerpf(50.0, 9.0, along) * rng.randf_range(0.7, 1.05)
		var side := -1.0 if i % 2 == 0 else 1.0
		var angle := PI / 2.0 - side * rng.randf_range(0.75, 1.15)
		var from := Vector2(64, 2 + along * 112.0)
		_stamp_leaf(image, from + Vector2.from_angle(angle) * length * 0.5, angle, length * 0.55, 1.9, rng.randf_range(0.55, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## One pointed oval, lighter along the middle.
static func _stamp_leaf(image: Image, at: Vector2, angle: float, length: float, width: float, light: float) -> void:
	var along := Vector2.from_angle(angle)
	var across := along.orthogonal()
	var reach := ceili(length) + 1
	for y in range(maxi(0, int(at.y) - reach), mini(128, int(at.y) + reach + 1)):
		for x in range(maxi(0, int(at.x) - reach), mini(128, int(at.x) + reach + 1)):
			var to := Vector2(x, y) - at
			var u := to.dot(along) / length
			var v := absf(to.dot(across)) / width
			if absf(u) < 1.0 and v < 1.0 - u * u:
				var shade := light * (1.0 if v > 0.2 else 1.12)
				image.set_pixel(x, y, Color(shade, shade, shade * 0.92, 1.0))
