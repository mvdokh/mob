class_name BodyPlans
## Faces, hands, clothes and armor. Each piece hangs from one joint of a Puppet, lies over its
## plain shape, and is only drawn up close. All are made once and shared, so a crowd stays cheap.
## People look along -Z. A `kind` is one of Raider.Kind, or VILLAGER.

const VILLAGER := -1
const LOOKS := 12                  ## Different faces.
const DRESSES := 4                 ## Different clothes for your people.
const HAIR_STYLES: Array[int] = [0, 1, 2, 3, 1, 0, 3, 2, 0, 3, 1, 2]
const BEARDS: Array[int] = [1, 0, 0, 2, 0, 3, 1, 0, 2, 0, 0, 1]
const RED_BEARDS: Array[int] = [2, 1, 3, 2, 1, 2, 3, 2, 1, 3, 2, 1]
const EYES: Array[Color] = [Color(0.26, 0.15, 0.08), Color(0.22, 0.38, 0.52), Color(0.26, 0.36, 0.18)]
const LEATHER := Color(0.31, 0.19, 0.12)
const DARK := Color(0.13, 0.10, 0.08)
const STEEL := Color(0.66, 0.69, 0.73)
const IRON := Color(0.20, 0.19, 0.20)
const BRASS := Color(0.80, 0.58, 0.24)
const ROPE := Color(0.66, 0.55, 0.37)
const BONE := Color(0.80, 0.74, 0.60)
const FUR := Color(0.30, 0.22, 0.16)
const BLUE := Color(0.20, 0.36, 0.56)
const BLOOD := Color(0.36, 0.07, 0.06)
const FLAT := Vector3(1.0, 1.0, 0.69)  ## A chest is wider than it's deep.

static var _meshes: Dictionary[String, ArrayMesh] = {}


## Makes them all ahead of time, so the first raid doesn't stutter.
static func prepare() -> void:
	for look in LOOKS:
		head(look, VILLAGER)
		hair(look)
		for side: float in [-1.0, 1.0]:
			forearm(look, VILLAGER, side)
		for kind: int in Raider.Kind.values():
			head(look, kind)
			for side: float in [-1.0, 1.0]:
				forearm(look, kind, side)
	for kind: int in [VILLAGER] + Raider.Kind.values():
		for dress in DRESSES if kind == VILLAGER else 1:
			chest(dress, kind)
		for side: float in [-1.0, 1.0]:
			arm(kind, side)
		skirt(kind)
		shin(kind)
		foot(kind)
		helmet(kind)
	for one: Callable in [straw_hat, vest, cape, loot]:
		one.call()


static func skin_of(look: int) -> Color:
	return Puppet.SKINS[look % 4]


static func hair_of(look: int) -> Color:
	@warning_ignore("integer_division")
	return Puppet.HAIRS[(look / 4 + look) % 4]


static func head(look: int, kind: int) -> ArrayMesh:
	return _made("head %d %d" % [look, kind], _head.bind(look, kind))


static func hair(look: int) -> ArrayMesh:
	return _made("hair %d" % look, _hair.bind(look))


static func chest(dress: int, kind: int) -> ArrayMesh:
	return _made("chest %d %d" % [dress, kind], _chest.bind(dress, kind))


static func skirt(kind: int) -> ArrayMesh:
	return _made("skirt %d" % kind, _skirt.bind(kind))


static func arm(kind: int, side: float) -> ArrayMesh:
	return _made("arm %d %d" % [kind, side], _arm.bind(kind, side))


static func forearm(look: int, kind: int, side: float) -> ArrayMesh:
	return _made("forearm %d %d %d" % [look % 4, kind, side], _forearm.bind(skin_of(look), kind, side))


static func shin(kind: int) -> ArrayMesh:
	return _made("shin %d" % kind, _shin.bind(kind))


static func foot(kind: int) -> ArrayMesh:
	return _made("foot %d" % kind, _foot.bind(kind))


static func helmet(kind: int) -> ArrayMesh:
	return _made("helmet %d" % kind, _helmet.bind(kind))


static func straw_hat() -> ArrayMesh:
	return _made("straw hat", _straw_hat)


## What your fighters wear over their clothes.
static func vest() -> ArrayMesh:
	return _made("vest", _vest)


static func cape() -> ArrayMesh:
	return _made("cape", _cape)


## The sack a thief runs off with.
static func loot() -> ArrayMesh:
	return _made("loot", _loot)


static func _made(called: String, maker: Callable) -> ArrayMesh:
	if not _meshes.has(called):
		var kit := Kit.new()
		maker.call(kit)
		_meshes[called] = kit.join_worn()
	return _meshes[called]


static func _around(angle: float, wide: float, up: float, deep := 1.0) -> Vector3:
	return Vector3(sin(angle) * wide, up, -cos(angle) * wide * deep)


# --- Heads ---

static func _head(kit: Kit, look: int, kind: int) -> void:
	var skin := skin_of(look)
	var hairs := hair_of(look)
	var shade := skin.darkened(0.22)
	var warm := skin.lerp(Color(0.62, 0.20, 0.16), 0.22)
	# Skull, cheeks, jaw and neck.
	kit.turned([Vector2(0.0, -0.064), Vector2(0.046, -0.060), Vector2(0.078, -0.040), Vector2(0.100, 0.0), Vector2(0.116, 0.05), Vector2(0.125, 0.10), Vector2(0.128, 0.15), Vector2(0.118, 0.20), Vector2(0.086, 0.238), Vector2(0.046, 0.255), Vector2(0.0, 0.259)],
		Vector3.ZERO, skin, Vector3.ZERO, 20, "skin", Vector3(0.965, 1.0, 1.08))
	kit.turned([Vector2(0.074, -0.150), Vector2(0.066, -0.10), Vector2(0.062, -0.04), Vector2(0.060, 0.02)], Vector3(0, 0, 0.012), shade.lightened(0.10), Vector3.ZERO, 14, "skin")
	kit.ball(0.050, Vector3(0, -0.030, -0.074), skin, Vector3(1.15, 0.72, 0.92), 12, "skin")
	# Nose and mouth.
	kit.tube([Vector3(0, 0.140, -0.126), Vector3(0, 0.112, -0.143), Vector3(0, 0.084, -0.160), Vector3(0, 0.070, -0.152)], [0.009, 0.013, 0.018, 0.012], warm.lerp(skin, 0.5), 9, "skin")
	kit.tube([Vector3(-0.031, 0.020, -0.116), Vector3(-0.012, 0.016, -0.128), Vector3(0.012, 0.016, -0.128), Vector3(0.031, 0.020, -0.116)], [0.003, 0.0075, 0.0075, 0.003], skin.lerp(Color(0.52, 0.15, 0.13), 0.42), 7, "skin", Vector2(1.0, 0.8))
	kit.tube([Vector3(-0.029, 0.0215, -0.119), Vector3(0, 0.0195, -0.1335), Vector3(0.029, 0.0215, -0.119)], 0.0014, Color(0.16, 0.06, 0.05), 5, "skin")
	for side: float in [-1.0, 1.0]:
		kit.ball(0.0085, Vector3(side * 0.0145, 0.074, -0.147), warm.lerp(skin, 0.5), Vector3.ONE, 7, "skin")
		kit.ball(0.034, Vector3(side * 0.060, 0.056, -0.079), skin.lerp(warm, 0.10), Vector3(0.95, 0.85, 0.72), 10, "skin")
		# Eyes: white, color, pupil, a glint, a lid and a brow.
		var eye := Vector3(side * 0.045, 0.117, -0.114)
		kit.ball(0.0195, eye, Color(0.90, 0.88, 0.84), Vector3(1.15, 0.72, 0.72), 10, "skin")
		kit.ball(0.0100, eye + Vector3(0, 0, -0.0085), EYES[look % EYES.size()], Vector3(1, 1, 0.65), 9, "skin")
		kit.ball(0.0055, eye + Vector3(0, 0, -0.0128), Color(0.02, 0.02, 0.02), Vector3(1, 1, 0.6), 7, "skin")
		kit.ball(0.0018, eye + Vector3(0.0030, 0.0035, -0.0155), Color.WHITE, Vector3.ONE, 6, "glow")
		kit.tube([eye + Vector3(-0.0245, 0.000, 0.004), eye + Vector3(-0.012, 0.0135, -0.008), eye + Vector3(0.012, 0.0135, -0.008), eye + Vector3(0.0245, 0.000, 0.004)], 0.0050, shade, 6, "skin")
		var frown := 0.010 if kind != VILLAGER else 0.0
		kit.tube([Vector3(side * 0.018, 0.150 - frown, -0.133), Vector3(side * 0.044, 0.157, -0.129), Vector3(side * 0.074, 0.147, -0.108)], [0.0065, 0.0075, 0.0030], hairs.darkened(0.15), 6, "cloth", Vector2(1.0, 0.75))
		# An ear with a fold in it.
		kit.ball(0.030, Vector3(side * 0.123, 0.098, 0.010), skin, Vector3(0.36, 1.10, 0.74), 10, "skin")
		kit.ball(0.017, Vector3(side * 0.131, 0.100, 0.006), shade, Vector3(0.36, 1.10, 0.74), 8, "skin")
	if kind == Raider.Kind.THIEF:  # A mask over nose and mouth, knotted behind.
		kit.ball(0.131, Vector3(0, 0.030, -0.008), DARK.lightened(0.03), Vector3(1.0, 0.66, 1.16), 16, "cloth")
		kit.ball(0.026, Vector3(0, 0.060, 0.145), DARK, Vector3(1.2, 0.8, 0.8), 8, "cloth")
		return
	_beard(kit, (BEARDS if kind == VILLAGER else RED_BEARDS)[look], hairs)
	if kind != VILLAGER and kind != Raider.Kind.BRUTE:  # War paint.
		var paint: Color = [Color(0.06, 0.05, 0.05), Color(0.70, 0.66, 0.60), Color(0.42, 0.05, 0.05)][look % 3]
		for side: float in [-1.0, 1.0]:
			for i in 2:
				var y := 0.080 - i * 0.022
				kit.tube([Vector3(side * 0.036, y, -0.125 + i * 0.002), Vector3(side * 0.066, y + 0.003, -0.1170), Vector3(side * 0.096, y + 0.006, -0.088)], [0.0070, 0.0070, 0.0040], paint, 6, "skin", Vector2(0.6, 1.0))


static func _beard(kit: Kit, style: int, color: Color) -> void:
	if style == 0:
		return
	for side: float in [-1.0, 1.0]:  # Every beard has a moustache.
		kit.tube([Vector3(0, 0.044, -0.142), Vector3(side * 0.024, 0.036, -0.135), Vector3(side * 0.046, 0.016, -0.114)], [0.009, 0.0115, 0.004], color, 7, "cloth")
	if style == 3:
		return
	var long := 0.030 if style == 1 else 0.115
	for i in 11:  # Locks along the jaw, longest at the chin.
		var share := (i - 5) / 5.0
		var top := _around(share * 1.62, 0.108, 0.020 + 0.060 * absf(share), 1.04)
		var low := _around(share * 1.10, 0.080, -0.055 - long * (1.0 - absf(share) * 0.85), 1.18)
		kit.tube([top, top.lerp(low, 0.5) * Vector3(1.10, 1.0, 1.10), low], [0.012, 0.026, 0.006 if style == 2 else 0.016], color.darkened(0.10 * (i % 2)), 7, "cloth")
	if style == 2:  # Braided, with a ring.
		kit.turned([Vector2(0.017, -0.010), Vector2(0.021, 0.0), Vector2(0.017, 0.010)], Vector3(0, -0.150, -0.102), BRASS, Vector3(0.2, 0, 0), 9, "brass")
		kit.tube([Vector3(0, -0.140, -0.100), Vector3(0, -0.190, -0.104), Vector3(0, -0.225, -0.098)], [0.016, 0.019, 0.004], color, 8, "cloth")


static func _hair(kit: Kit, look: int) -> void:
	var color := hair_of(look)
	var style := HAIR_STYLES[look]
	var crown := Vector3(0.0, 0.282, 0.018)
	if style == 3:  # Curls.
		var count := 58
		for i in count:
			var up := 1.0 - 1.12 * i / float(count)
			var wide := sqrt(maxf(0.0, 1.0 - up * up))
			var spot := Vector3(cos(i * 2.4) * wide * 0.128, 0.140 + up * 0.136, sin(i * 2.4) * wide * 0.134 + 0.022)
			if spot.z < -0.055 and spot.y < 0.180:
				continue
			kit.ball(0.030 + 0.006 * (i % 3), spot, color.lightened(0.05 * (i % 3)), Vector3.ONE, 7, "cloth")
		return
	var reach: float = [0.050, -0.110, 0.060][style]
	var count := 22
	for i in count:  # Strands from the crown down, all the way around but for the face.
		var angle := lerpf(0.86, TAU - 0.86, i / float(count - 1))
		var out := _around(angle, 0.138, 0.165, 1.06) + Vector3(0, 0, 0.016)
		var low := _around(angle, 0.128 if style != 1 else 0.142, reach + 0.018 * (i % 3), 1.06) + Vector3(0, 0, 0.018)
		kit.tube([crown, out.lerp(crown, 0.45) + Vector3.UP * 0.036, out, low], [0.012, 0.026, 0.025, 0.010], color.lightened(0.055 * (i % 3)), 6, "cloth")
	for i in 7:  # A fringe, swept to one side.
		var start := Vector3(-0.030 + i * 0.012, 0.274, -0.030)
		var end := Vector3(-0.092 + i * 0.031, 0.186 + 0.010 * (i % 2), -0.134 + absf(i - 3.0) * 0.010)
		kit.tube([crown, start, start.lerp(end, 0.62) + Vector3(0, 0.026, -0.030), end], [0.010, 0.022, 0.022, 0.006], color.lightened(0.055 * (i % 3)), 6, "cloth")
	if style == 2:  # Tied back.
		kit.turned([Vector2(0.026, -0.010), Vector2(0.031, 0.0), Vector2(0.026, 0.010)], Vector3(0, 0.186, 0.166), LEATHER, Vector3(1.0, 0, 0), 9, "leather")
		kit.tube([Vector3(0, 0.200, 0.140), Vector3(0, 0.176, 0.192), Vector3(0, 0.090, 0.212), Vector3(0.01, -0.020, 0.198), Vector3(0.012, -0.070, 0.186)], [0.026, 0.034, 0.036, 0.024, 0.005], color, 9, "cloth")


static func _straw_hat(kit: Kit) -> void:
	var straw := Color(0.74, 0.58, 0.30)
	for i in 9:  # Braided rings, a little uneven.
		var wide := 0.142 + i * 0.0185
		kit.turned([Vector2(wide - 0.012, 0.004), Vector2(wide, 0.0135), Vector2(wide + 0.012, 0.004), Vector2(wide, -0.012)], Vector3(0, -0.0035 * i + 0.012, 0), straw.darkened(0.09 * (i % 2)), Vector3(0.012 * (i % 3 - 1), 0, 0), 22, "cloth")
	for i in 7:
		var up := i * 0.0185
		var wide := 0.140 - 0.006 * i - 0.0011 * i * i
		kit.turned([Vector2(wide - 0.002, up - 0.012), Vector2(wide + 0.006, up), Vector2(wide - 0.004, up + 0.012)], Vector3.ZERO, straw.darkened(0.09 * ((i + 1) % 2)), Vector3.ZERO, 18, "cloth")
	kit.turned([Vector2(0.066, 0.112), Vector2(0.090, 0.120), Vector2(0.072, 0.134), Vector2(0.0, 0.137)], Vector3.ZERO, straw, Vector3.ZERO, 16, "cloth")
	kit.turned([Vector2(0.146, 0.008), Vector2(0.149, 0.012), Vector2(0.142, 0.044), Vector2(0.136, 0.046)], Vector3.ZERO, Color(0.52, 0.13, 0.10), Vector3.ZERO, 18, "cloth")
	for i in 16:  # Loose ends.
		var angle := i * 2.4
		kit.tube([_around(angle, 0.288, -0.016), _around(angle + 0.05, 0.312 + 0.006 * (i % 3), -0.026 + 0.008 * (i % 3))], [0.0030, 0.0010], straw.lightened(0.15), 4, "cloth")


static func _helmet(kit: Kit, kind: int) -> void:
	match kind:
		Raider.Kind.ARCHER:
			_hood(kit, Color(0.33, 0.10, 0.08))
			return
		Raider.Kind.THIEF:
			_hood(kit, Color(0.09, 0.09, 0.10))
			return
		Raider.Kind.BRUTE:
			_great_helm(kit)
			return
	var is_red := kind != VILLAGER
	var is_chief := kind == Raider.Kind.CHIEF
	var plate := IRON if is_red else STEEL.darkened(0.12)
	var trim := BRASS if is_chief or not is_red else IRON.lightened(0.16)
	var look := "iron" if is_red else "steel"
	var egg := Vector3(1.0, 1.0, 1.08)
	kit.turned([Vector2(0.157, -0.014), Vector2(0.158, 0.02), Vector2(0.151, 0.075), Vector2(0.128, 0.125), Vector2(0.088, 0.158), Vector2(0.044, 0.174), Vector2(0.0, 0.178)], Vector3.ZERO, plate, Vector3.ZERO, 22, look, egg)
	kit.turned([Vector2(0.158, -0.022), Vector2(0.166, -0.018), Vector2(0.166, 0.016), Vector2(0.158, 0.022)], Vector3.ZERO, trim, Vector3.ZERO, 22, "brass" if trim == BRASS else look, egg)
	for turn: float in [0.0, PI / 2.0]:  # Ribs over the top.
		var rib: Array[Vector3] = []
		for i in 11:
			var angle := lerpf(-1.45, 1.45, i / 10.0)
			var spot := Vector3(sin(angle) * 0.157, cos(angle) * 0.176 + 0.004, 0).rotated(Vector3.UP, turn)
			rib.append(spot * egg)
		kit.tube(rib, 0.0085, trim, 6, "brass" if trim == BRASS else look)
	for i in 10:
		var spot := _around(TAU * i / 10.0 + 0.3, 0.1665, 0.0, 1.08)
		kit.rivet(spot, spot, 0.0065, STEEL if is_red else BRASS, "steel" if is_red else "brass")
	# A guard for the nose, and one for each cheek.
	kit.block(Vector3(0.024, 0.115, 0.012), Vector3(0, -0.055, -0.180), trim, 0.004, Vector3.ZERO, "brass" if trim == BRASS else look)
	for side: float in [-1.0, 1.0]:
		kit.plate([Vector2(-0.075, 0.0), Vector2(0.030, 0.0), Vector2(0.018, -0.100), Vector2(-0.030, -0.135), Vector2(-0.062, -0.100)], 0.010, Vector3(side * 0.146, -0.012, -0.020), plate.lightened(0.05), Vector3(0, side * 0.34, side * 0.14), look, [], 0.003)
		kit.rivet(Vector3(side * 0.156, -0.030, -0.030), Vector3(side, 0, 0), 0.0065, BRASS, "brass")
	if not is_red:  # Mail that hangs down over the neck.
		for i in 6:
			var wide := 0.150 + 0.0035 * i
			for part in 1:
				var ring: Array[Vector3] = []
				for j in 17:
					ring.append(_around(lerpf(1.05, TAU - 1.05, j / 16.0), wide, -0.024 - i * 0.017, 1.02))
				kit.tube(ring, 0.0098, STEEL.darkened(0.30 + 0.12 * (i % 2)), 6, "steel")
		return
	var big := 1.55 if is_chief else 1.0
	for side: float in [-1.0, 1.0]:  # Horns, ringed near the root.
		var horn := Kit.smooth([Vector3(side * 0.140, 0.050, 0), Vector3(side * (0.150 + 0.065 * big), 0.075, -0.004), Vector3(side * (0.160 + 0.120 * big), 0.075 + 0.075 * big, -0.012 * big), Vector3(side * (0.150 + 0.115 * big), 0.075 + 0.170 * big, -0.045 * big)], 4)
		var widths: Array[float] = []
		for i in horn.size():
			widths.append(lerpf(0.037, 0.004, pow(i / float(horn.size() - 1), 1.25)) * (1.15 if is_chief else 1.0))
		kit.tube(horn, widths, BONE, 10, "skin")
		for i in 3:
			var way := (horn[i + 2] - horn[i + 1]).normalized()
			kit.turned([Vector2(widths[i + 1] * 0.98, -0.006), Vector2(widths[i + 1] * 1.16, 0.0), Vector2(widths[i + 1] * 0.98, 0.006)], horn[i + 1], BONE.darkened(0.35) if i > 0 else trim, Basis(Quaternion(Vector3.UP, way)).get_euler(), 10, "skin" if i > 0 else look)
	if is_chief:  # A crown of points.
		for i in 9:
			var spot := _around(TAU * i / 9.0, 0.164, 0.045, 1.08)
			kit.tube([spot + Vector3.DOWN * 0.03, spot + Vector3.UP * (0.055 if i % 2 == 0 else 0.030)], [0.015, 0.002], BRASS, 4, "brass")


## Bands of cloth that arch over the head, open at the face.
static func _hood(kit: Kit, color: Color) -> void:
	kit.ball(0.168, Vector3(0, -0.012, 0.052), color.darkened(0.14), Vector3(1.0, 1.06, 0.92), 18, "cloth")
	var count := 9
	for i in count:
		var share := i / float(count - 1)
		var deep := lerpf(-0.118, 0.168, share)
		var high := 0.166 * sqrt(maxf(0.05, 1.0 - pow(share * 1.03 - 0.30, 2.0) * 1.75))
		var arch: Array[Vector3] = []
		for j in 13:
			var angle := lerpf(-2.15, 2.15, j / 12.0)
			arch.append(Vector3(sin(angle) * high * 0.98, cos(angle) * high * 1.02 + 0.006 - 0.030 * share, deep))
		kit.tube(arch, 0.028, color.darkened(0.10 * (i % 2)), 7, "cloth", Vector2(1.0, 0.55), Vector3.BACK)
	kit.tube([Vector3(0, 0.110, 0.140), Vector3(0, 0.060, 0.215), Vector3(0.010, -0.040, 0.235)], [0.060, 0.032, 0.006], color, 8, "cloth")  # The point hangs down.
	kit.turned([Vector2(0.262, -0.300), Vector2(0.266, -0.285), Vector2(0.236, -0.225), Vector2(0.168, -0.172), Vector2(0.112, -0.130)], Vector3(0, 0, 0.010), color.darkened(0.06), Vector3.ZERO, 20, "cloth", Vector3(1.0, 1.0, 0.80))
	kit.turned([Vector2(0.012, -0.004), Vector2(0.015, 0.0), Vector2(0.0, 0.006)], Vector3(0, -0.172, -0.125), BRASS, Vector3(-PI / 2.0, 0, 0), 10, "brass")


static func _great_helm(kit: Kit) -> void:
	var egg := Vector3(1.0, 1.0, 1.08)
	kit.turned([Vector2(0.136, -0.185), Vector2(0.150, -0.180), Vector2(0.163, -0.06), Vector2(0.166, 0.035), Vector2(0.150, 0.095), Vector2(0.105, 0.150), Vector2(0.050, 0.172), Vector2(0.0, 0.176)], Vector3.ZERO, IRON, Vector3.ZERO, 20, "iron", egg)
	for up: float in [-0.165, 0.030]:
		kit.turned([Vector2(0.158, up - 0.014), Vector2(0.171, up - 0.010), Vector2(0.171, up + 0.010), Vector2(0.160, up + 0.014)], Vector3.ZERO, IRON.lightened(0.14), Vector3.ZERO, 20, "iron", egg)
	kit.block(Vector3(0.030, 0.225, 0.016), Vector3(0, -0.068, -0.180), IRON.lightened(0.14), 0.004, Vector3.ZERO, "iron")
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0.075, 0.017, 0.020), Vector3(side * 0.056, -0.012, -0.168), Color(0.01, 0.01, 0.01), 0.003, Vector3(0, side * -0.34, 0), "skin")
		kit.ball(0.0060, Vector3(side * 0.052, -0.012, -0.1800), Color(1.0, 0.34, 0.12), Vector3(1.5, 0.8, 0.6), 7, "glow")
		for i in 6:  # Holes to breathe through.
			kit.ball(0.0060, Vector3(side * (0.040 + 0.022 * (i % 3)), -0.085 - 0.030 * floorf(i / 3.0), -0.171 + 0.011 * (i % 3)), Color(0.01, 0.01, 0.01), Vector3(1, 1, 0.8), 6, "skin")
		# Ram's horns, curled around the side.
		var curl: Array[Vector3] = []
		var widths: Array[float] = []
		for i in 15:
			var angle := 1.9 - i * 0.40
			var out := 0.092 - i * 0.0042
			curl.append(Vector3(side * (0.165 + 0.0055 * i), 0.030 + sin(angle) * out, 0.045 - cos(angle) * out))
			widths.append(lerpf(0.040, 0.006, i / 14.0))
		kit.tube(curl, widths, BONE.darkened(0.25), 9, "skin")
		for i in range(1, 9):
			kit.ball(widths[i] * 1.06, curl[i], BONE.darkened(0.45), Vector3(1.0, 0.35, 1.0), 8, "skin", Vector3(-1.9 + i * 0.40, 0, 0))


# --- Bodies ---

static func _chest(kit: Kit, dress: int, kind: int) -> void:
	kit.turned([Vector2(0.161, 0.052), Vector2(0.162, 0.12), Vector2(0.168, 0.20), Vector2(0.178, 0.29), Vector2(0.190, 0.37), Vector2(0.1995, 0.45), Vector2(0.196, 0.50), Vector2(0.182, 0.550), Vector2(0.150, 0.595), Vector2(0.108, 0.628), Vector2(0.078, 0.640)], Vector3.ZERO, Color.WHITE, Vector3.ZERO, 22, "tunic", FLAT)
	for i in 8:  # Creases gathered by the belt.
		var angle := TAU * (i + 0.5) / 8.0
		kit.tube([_around(angle, 0.160, 0.105, 0.69), _around(angle + 0.10, 0.171, 0.170, 0.69), _around(angle + 0.16, 0.176, 0.260, 0.69)], [0.012, 0.009, 0.001], Color.WHITE, 6, "tunic")
	_belt(kit, kind, dress)
	match kind:
		VILLAGER:
			_villager_top(kit, dress)
		Raider.Kind.THIEF:
			_strap(kit, -1.0, DARK)
			for i in 4:  # Throwing knives.
				var at := Vector3(0.090 - i * 0.050, 0.440 - i * 0.075, -0.142 - 0.004 * (i % 2))
				kit.block(Vector3(0.016, 0.052, 0.012), at, DARK.lightened(0.10), 0.003, Vector3(0, 0, -0.5), "leather")
				kit.block(Vector3(0.010, 0.036, 0.008), at + Vector3(0.021, 0.036, 0), STEEL, 0.002, Vector3(0, 0, -0.5))
		Raider.Kind.ARCHER:
			_strap(kit, 1.0, LEATHER)
			_quiver(kit)
		_:
			for side: float in [-1.0, 1.0]:
				_strap(kit, side, LEATHER.darkened(0.15))
			var ring := Vector3(0, 0.330, -0.144)
			kit.turned([Vector2(0.030, -0.006), Vector2(0.036, 0.0), Vector2(0.030, 0.006), Vector2(0.024, 0.0), Vector2(0.030, -0.006)], ring, IRON.lightened(0.2), Vector3(PI / 2.0, 0, 0), 14, "iron")
			if kind == Raider.Kind.CHIEF:  # A gold plate instead, with a red stone.
				kit.turned([Vector2(0.044, 0.0), Vector2(0.044, 0.008), Vector2(0.026, 0.016), Vector2(0.0, 0.018)], ring, BRASS, Vector3(-PI / 2.0, 0, 0), 16, "brass")
				kit.ball(0.014, ring + Vector3(0, 0, -0.018), Color(0.60, 0.05, 0.05), Vector3(1, 1, 0.6), 9, "glass")
			else:  # Teeth on a string.
				for i in 7:
					var angle := lerpf(-0.75, 0.75, i / 6.0)
					var foot := _around(angle, 0.170, 0.548 - 0.030 * cos(angle * 2.0), 0.80)
					kit.tube([foot, foot + Vector3(0, -0.042, -0.012)], [0.0085, 0.001], BONE, 6, "skin")
			_fur_collar(kit, 1.12 if kind == Raider.Kind.BRAWLER else 1.30)


static func _belt(kit: Kit, kind: int, dress: int) -> void:
	var leather := DARK.lightened(0.05) if kind != VILLAGER else LEATHER if dress % 2 == 0 else LEATHER.darkened(0.25)
	var wide := 0.034 if kind in [Raider.Kind.BRUTE, Raider.Kind.CHIEF] else 0.024
	var egg := Vector3(1.0, 1.0, 0.77)
	kit.turned([Vector2(0.171, 0.088 - wide), Vector2(0.183, 0.090 - wide), Vector2(0.183, 0.090 + wide), Vector2(0.171, 0.092 + wide)], Vector3.ZERO, leather, Vector3.ZERO, 22, "leather", egg)
	var front := Vector3(0, 0.090, -0.144)
	if kind == Raider.Kind.CHIEF or kind == Raider.Kind.BRUTE:
		kit.turned([Vector2(0.044, 0.0), Vector2(0.046, 0.006), Vector2(0.030, 0.014), Vector2(0.0, 0.016)], front, BRASS if kind == Raider.Kind.CHIEF else IRON.lightened(0.15), Vector3(-PI / 2.0, 0, 0), 14, "brass" if kind == Raider.Kind.CHIEF else "iron")
	else:  # A square buckle with a pin, and the end of the belt hanging down.
		for part: Array in [[Vector3(0.050, 0.008, 0.008), Vector3(0, 0.020, 0)], [Vector3(0.050, 0.008, 0.008), Vector3(0, -0.020, 0)], [Vector3(0.008, 0.046, 0.008), Vector3(0.022, 0, 0)], [Vector3(0.008, 0.046, 0.008), Vector3(-0.022, 0, 0)], [Vector3(0.036, 0.005, 0.007), Vector3(0.004, 0, -0.002)]]:
			kit.block(part[0], front + part[1], BRASS, 0.002, Vector3.ZERO, "brass")
		kit.block(Vector3(0.026, 0.130, 0.007), front + Vector3(0.052, -0.055, 0.004), leather, 0.002, Vector3(0.10, -0.25, 0.10), "leather")
	# A pouch on one hip and a knife on the other.
	var pouch := Vector3(0.146, 0.052, -0.082)
	kit.block(Vector3(0.070, 0.074, 0.044), pouch, LEATHER, 0.012, Vector3(0, -0.85, 0), "leather")
	kit.block(Vector3(0.074, 0.038, 0.050), pouch + Vector3(0, 0.022, 0), LEATHER.darkened(0.2), 0.010, Vector3(0, -0.85, 0), "leather")
	kit.rivet(pouch + Vector3(0.018, 0.010, -0.018), Vector3(0.7, 0, -0.7), 0.007, BRASS, "brass")
	kit.tube([Vector3(-0.176, 0.105, 0.020), Vector3(-0.190, 0.020, 0.035), Vector3(-0.196, -0.060, 0.052)], [0.017, 0.015, 0.007], DARK.lightened(0.08), 7, "leather", Vector2(0.6, 1.3))
	kit.tube([Vector3(-0.174, 0.112, 0.018), Vector3(-0.168, 0.170, 0.006)], [0.011, 0.013], Color(0.40, 0.25, 0.14), 7, "handle")


## Your people at work: laced at the neck, with something different on each.
static func _villager_top(kit: Kit, dress: int) -> void:
	var trims: Array[Color] = [Color(0.46, 0.30, 0.18), Color(0.56, 0.14, 0.11), Color(0.20, 0.32, 0.44), Color(0.26, 0.36, 0.20)]
	var trim := trims[dress]
	var collar: Array[Vector3] = []
	for i in 17:
		var angle := lerpf(0.24, TAU - 0.24, i / 16.0)
		collar.append(_around(angle, 0.092, 0.628 - 0.012 * cos(angle), 0.80) + Vector3(0, 0, 0.006))
	kit.tube(collar, 0.0115, trim, 7, "cloth")
	for side: float in [-1.0, 1.0]:
		kit.tube([Vector3(side * 0.022, 0.616, -0.074), Vector3(side * 0.018, 0.570, -0.112), Vector3(0, 0.495, -0.140)], 0.0080, trim, 6, "cloth")
	for i in 3:
		for side: float in [-1.0, 1.0]:
			kit.tube([Vector3(side * 0.018, 0.588 - i * 0.026, -0.103 - i * 0.012), Vector3(-side * 0.016, 0.566 - i * 0.026, -0.114 - i * 0.011)], 0.0024, ROPE, 5, "cloth")
	match dress:
		0:  # A bag on a strap.
			_strap(kit, 1.0, LEATHER)
			kit.block(Vector3(0.062, 0.130, 0.150), Vector3(-0.190, 0.020, 0.055), LEATHER.lightened(0.05), 0.018, Vector3(0, 0.15, 0), "leather")
			kit.block(Vector3(0.068, 0.072, 0.156), Vector3(-0.192, 0.054, 0.055), LEATHER.darkened(0.2), 0.014, Vector3(0, 0.15, 0), "leather")
		1:  # An open leather vest.
			for side: float in [-1.0, 1.0]:
				for i in 7:
					var angle := side * lerpf(0.42, PI, i / 6.0)
					kit.tube([_around(angle, 0.183, 0.140, 0.72), _around(angle, 0.190, 0.260, 0.72), _around(angle, 0.206, 0.420, 0.72), _around(angle, 0.190, 0.540, 0.72), _around(angle, 0.128, 0.622, 0.74)], [0.046, 0.050, 0.056, 0.050, 0.032], LEATHER.lightened(0.06), 6, "leather", Vector2(1.0, 0.16), _around(angle, 1.0, 0.0))
				for up: float in [0.24, 0.32, 0.40]:
					kit.rivet(_around(side * 0.27, 0.196, up, 0.76), _around(side * 0.27, 1.0, 0.0), 0.0085, BRASS, "brass")
		2:  # A scarf, knotted in front.
			for i in 2:
				var loop: Array[Vector3] = []
				for j in 15:
					var angle := TAU * j / 14.0
					loop.append(_around(angle, 0.092 + 0.012 * i, 0.632 - 0.026 * i - 0.022 * cos(angle), 0.92) + Vector3(0, 0, 0.004))
				kit.tube(loop, 0.022, trim.lightened(0.06 * i), 8, "cloth")
			kit.ball(0.026, Vector3(0.012, 0.578, -0.112), trim, Vector3(1.1, 0.9, 0.8), 9, "cloth")
			for i in 2:
				kit.tube([Vector3(0.012, 0.572, -0.118), Vector3(0.004 + 0.034 * i, 0.520, -0.146), Vector3(-0.012 + 0.052 * i, 0.450 + 0.020 * i, -0.154)], [0.010, 0.022, 0.026], trim.darkened(0.06 * i), 4, "cloth", Vector2(1.0, 0.25), Vector3.BACK)
		3:  # Work straps, crossed at the back.
			for side: float in [-1.0, 1.0]:
				kit.tube(Kit.smooth([Vector3(side * 0.074, 0.110, -0.128), Vector3(side * 0.082, 0.330, -0.142), Vector3(side * 0.092, 0.520, -0.120), Vector3(side * 0.095, 0.622, -0.010), Vector3(side * 0.070, 0.540, 0.120), Vector3(-side * 0.020, 0.330, 0.138), Vector3(-side * 0.074, 0.110, 0.128)], 3), 0.021, LEATHER.darkened(0.1), 4, "leather", Vector2(1.0, 0.20), Vector3.BACK)
				kit.block(Vector3(0.034, 0.026, 0.008), Vector3(side * 0.079, 0.250, -0.1435), BRASS, 0.003, Vector3.ZERO, "brass")


## A leather strap over one shoulder.
static func _strap(kit: Kit, side: float, color: Color) -> void:
	var path := Kit.smooth([Vector3(-side * 0.150, 0.135, -0.090), Vector3(-side * 0.060, 0.260, -0.140), Vector3(side * 0.050, 0.420, -0.146), Vector3(side * 0.120, 0.555, -0.100), Vector3(side * 0.140, 0.602, 0.0), Vector3(side * 0.110, 0.545, 0.105), Vector3(side * 0.030, 0.400, 0.146), Vector3(-side * 0.080, 0.240, 0.136), Vector3(-side * 0.165, 0.130, 0.070)], 3)
	kit.tube(path, 0.029, color, 4, "leather", Vector2(0.22, 1.0), Vector3(-side * 0.75, 0.55, 0).normalized())
	for i: int in [2, 5, 8]:
		kit.rivet(path[i] + Vector3(0, 0, -0.006), Vector3(0, 0, -1), 0.0075, IRON.lightened(0.3), "iron")


static func _quiver(kit: Kit) -> void:
	var low := Vector3(-0.090, 0.170, 0.185)
	var high := Vector3(0.100, 0.560, 0.190)
	var turn := Basis(Quaternion(Vector3.UP, (high - low).normalized())).get_euler()
	kit.turned([Vector2(0.0, -0.005), Vector2(0.040, 0.0), Vector2(0.050, 0.22), Vector2(0.056, 0.42), Vector2(0.060, 0.424), Vector2(0.060, 0.445), Vector2(0.050, 0.446), Vector2(0.046, 0.36)], low, LEATHER, turn, 12, "leather")
	for i in 7:
		var out := Vector3(cos(i * 2.4) * 0.030, 0, sin(i * 2.4) * 0.030)
		var foot := high + out
		var tip := foot + (high - low).normalized() * (0.130 + 0.018 * (i % 3)) + out * 0.4
		kit.tube([foot, tip], 0.0045, Color(0.60, 0.44, 0.27), 5, "handle")
		for turned: float in [0.0, PI / 2.0]:
			var side := Vector3(cos(turned), 0, sin(turned)) * 0.016
			kit.tube([tip - (high - low).normalized() * 0.070, tip - (high - low).normalized() * 0.010], 0.013, [BLOOD.lightened(0.25), BONE][i % 2], 4, "cloth", Vector2(1.0, 0.10), side)


static func _fur_collar(kit: Kit, big: float) -> void:
	for row in 3:
		var count := 20 - row * 2
		for i in count:
			var angle := TAU * (i + 0.5 * (row % 2)) / count
			var top := _around(angle, 0.105 + 0.030 * row, 0.640 - 0.030 * row, 0.80)
			var low := _around(angle + 0.10, (0.168 + 0.036 * row) * lerpf(1.0, big, 0.5), 0.578 - 0.044 * row * big, 0.82)
			kit.tube([top, top.lerp(low, 0.5) + Vector3.UP * 0.020, low], [0.020, 0.024 * big, 0.003], FUR.lightened(0.09 * ((i + row) % 3)), 5, "cloth")


## Over the clothes of anyone with a spear or a rifle: padded leather, plates and a blue sash.
static func _vest(kit: Kit) -> void:
	var egg := Vector3(1.0, 1.0, 0.72)
	kit.turned([Vector2(0.172, 0.118), Vector2(0.180, 0.124), Vector2(0.186, 0.22), Vector2(0.197, 0.33), Vector2(0.210, 0.44), Vector2(0.204, 0.515), Vector2(0.176, 0.570), Vector2(0.130, 0.612), Vector2(0.108, 0.618)], Vector3.ZERO, LEATHER.lightened(0.04), Vector3.ZERO, 24, "leather", egg)
	for i in 10:  # Quilted seams.
		var angle := TAU * (i + 0.5) / 10.0
		kit.tube([_around(angle, 0.1815, 0.130, 0.72), _around(angle, 0.1985, 0.330, 0.72), _around(angle, 0.2110, 0.445, 0.72), _around(angle, 0.1800, 0.566, 0.72)], 0.0035, DARK, 5, "leather")
	# A small breastplate with a blue mark.
	for row in 3:
		var up := 0.300 + row * 0.072
		var plate: Array[Vector3] = []
		for j in 7:
			plate.append(_around(lerpf(-0.72, 0.72, j / 6.0), 0.200 + row * 0.0065, up, 0.745))
		kit.tube(plate, 0.040, STEEL.darkened(0.06 * row), 6, "steel", Vector2(0.22, 1.0))
		for side: float in [-1.0, 1.0]:
			kit.rivet(_around(side * 0.62, 0.210 + row * 0.0065, up, 0.745), _around(side * 0.62, 1.0, 0.0), 0.007, BRASS, "brass")
	kit.tube(Kit.smooth([Vector3(0.150, 0.590, -0.040), Vector3(0.110, 0.520, -0.150), Vector3(0.0, 0.360, -0.170), Vector3(-0.120, 0.180, -0.136), Vector3(-0.182, 0.110, -0.040)], 3), 0.030, BLUE, 4, "cloth", Vector2(0.24, 1.0), Vector3(0.6, 0.6, 0).normalized())
	for side: float in [-1.0, 1.0]:  # Shoulder plates.
		for i in 3:
			kit.turned([Vector2(0.086 - i * 0.003, -0.022), Vector2(0.084 - i * 0.003, -0.006), Vector2(0.062, 0.026), Vector2(0.028, 0.042), Vector2(0.0, 0.046)], Vector3(side * (0.206 + i * 0.023), 0.512 - i * 0.034, 0), STEEL.darkened(0.05 * i), Vector3(0, 0, side * (-0.45 - i * 0.26)), 14, "steel", Vector3(0.86, 1.0, 1.0))
		kit.rivet(Vector3(side * 0.222, 0.560, 0), Vector3(side * 0.4, 1, 0), 0.010, BRASS, "brass")


static func _cape(kit: Kit) -> void:
	for i in 9:
		var share := (i - 4) / 4.0
		var top := Vector3(share * 0.170, -0.010 - 0.030 * absf(share), 0.0 - 0.050 * absf(share))
		var low := Vector3(share * 0.290, -0.98 + 0.030 * (i % 2), 0.110 - 0.060 * absf(share) + 0.020 * (i % 2))
		kit.tube([top, top.lerp(low, 0.35) + Vector3(0, 0, 0.030), top.lerp(low, 0.70) + Vector3(0, 0, 0.030 * (i % 2)), low], [0.034, 0.044, 0.052, 0.058], BLOOD.lightened(0.05 * (i % 2)), 8, "cloth", Vector2(1.0, 0.40), Vector3.BACK)
	kit.tube([Vector3(-0.300, -0.965, 0.052), Vector3(0, -0.985, 0.122), Vector3(0.300, -0.965, 0.052)], 0.022, BRASS.darkened(0.2), 5, "cloth", Vector2(0.5, 1.0))


static func _loot(kit: Kit) -> void:
	var sack := Color(0.52, 0.42, 0.28)
	kit.turned([Vector2(0.0, 0.0), Vector2(0.120, 0.0), Vector2(0.170, 0.060), Vector2(0.176, 0.150), Vector2(0.140, 0.250), Vector2(0.060, 0.320), Vector2(0.036, 0.335), Vector2(0.062, 0.370), Vector2(0.0, 0.365)], Vector3.ZERO, sack, Vector3.ZERO, 14, "cloth")
	kit.turned([Vector2(0.040, -0.010), Vector2(0.050, 0.0), Vector2(0.040, 0.010)], Vector3(0, 0.334, 0), ROPE, Vector3.ZERO, 10, "cloth")
	kit.block(Vector3(0.09, 0.09, 0.006), Vector3(0.05, 0.150, 0.166), sack.darkened(0.25), 0.002, Vector3(0.1, 0.28, 0.2), "cloth")
	for i in 4:  # Bread and carrots stick out.
		kit.tube([Vector3(-0.03 + 0.02 * i, 0.330, 0), Vector3(-0.06 + 0.042 * i, 0.430 + 0.02 * (i % 2), 0.01 * i)], [0.020, 0.013], Color(0.82, 0.44, 0.14) if i % 2 == 0 else Color(0.70, 0.46, 0.20), 7, "skin")


static func _skirt(kit: Kit, kind: int) -> void:
	for i in 9:  # Soft folds, no two alike.
		var angle := TAU * i / 9.0 + 0.22 * sin(i * 2.7)
		kit.tube([_around(angle, 0.158, 0.010), _around(angle + 0.05, 0.193, -0.130), _around(angle + 0.09, 0.231, -0.279)], [0.004, 0.017 + 0.005 * (i % 3), 0.030 + 0.007 * (i % 3)], Color.WHITE, 8, "tunic", Vector2(1.0, 0.36), _around(angle, 1.0, 0.0))
	if kind == VILLAGER:
		var hem: Array[Vector3] = []
		for i in 29:
			hem.append(_around(TAU * i / 28.0, 0.231 + 0.005 * sin(i * 1.4), -0.270))
		kit.tube(hem, 0.011, Color(0.40, 0.29, 0.20), 6, "cloth", Vector2(0.55, 1.0))
		return
	if kind == Raider.Kind.THIEF:
		return
	var strips := 11
	for i in strips:  # Leather strips with studs.
		var angle := TAU * (i + 0.5) / strips
		var out := _around(angle, 1.0, 0.0)
		var low := -0.250 - 0.040 * (i % 3)
		var plate := IRON if kind == Raider.Kind.BRUTE else LEATHER.darkened(0.15 + 0.10 * (i % 2))
		kit.tube([_around(angle, 0.172, 0.010), _around(angle, 0.210, -0.130), _around(angle, 0.250, low)], [0.044, 0.048, 0.036], plate, 4, "iron" if kind == Raider.Kind.BRUTE else "leather", Vector2(1.0, 0.16), out)
		for j in 3:
			var share := 0.25 + j * 0.28
			kit.rivet(_around(angle, lerpf(0.182, 0.258, share), lerpf(0.010, low, share)), out, 0.0075, BRASS if kind == Raider.Kind.CHIEF else STEEL, "brass" if kind == Raider.Kind.CHIEF else "steel")


static func _arm(kit: Kit, kind: int, side: float) -> void:
	if kind == Raider.Kind.BRUTE:  # Bare, but for a spiked plate on each shoulder.
		for i in 2:
			kit.turned([Vector2(0.108 - i * 0.008, -0.060), Vector2(0.112 - i * 0.008, -0.040), Vector2(0.090, 0.030), Vector2(0.048, 0.072), Vector2(0.0, 0.084)], Vector3(side * 0.010, -0.045 * i, 0), IRON.lightened(0.05 * i), Vector3(0, 0, side * -0.30), 14, "iron")
		for i in 5:
			var angle := TAU * i / 5.0
			var foot := Vector3(side * 0.030 + cos(angle) * 0.055, 0.050, sin(angle) * 0.060)
			kit.tube([foot, foot + Vector3(cos(angle) * 0.045 + side * 0.030, 0.085, sin(angle) * 0.045)], [0.016, 0.001], STEEL, 6, "steel")
		return
	kit.turned([Vector2(0.050, -0.264), Vector2(0.064, -0.260), Vector2(0.067, -0.242), Vector2(0.059, -0.230), Vector2(0.062, -0.196), Vector2(0.0585, -0.165), Vector2(0.066, -0.125), Vector2(0.064, -0.090), Vector2(0.0705, -0.050), Vector2(0.0725, 0.0), Vector2(0.062, 0.040), Vector2(0.036, 0.064), Vector2(0.0, 0.073)], Vector3.ZERO, Color.WHITE, Vector3.ZERO, 14, "tunic")
	if kind == VILLAGER or kind == Raider.Kind.THIEF:
		return
	if side > 0.0 or kind == Raider.Kind.CHIEF:  # Studded leather on the fighting arm.
		for i in 3:
			kit.turned([Vector2(0.086 - i * 0.004, -0.046), Vector2(0.088 - i * 0.004, -0.030), Vector2(0.070, 0.018), Vector2(0.036, 0.046), Vector2(0.0, 0.054)], Vector3(side * 0.006, 0.026 - i * 0.042, 0), (IRON if kind == Raider.Kind.CHIEF else LEATHER).darkened(0.10 * i), Vector3(0, 0, side * -0.25), 13, "iron" if kind == Raider.Kind.CHIEF else "leather")
		for i in 6:
			var angle := TAU * i / 6.0
			var out := Vector3(cos(angle), 0.45, sin(angle)).normalized()
			kit.tube([Vector3(side * 0.012, 0.022, 0) + out * 0.074, Vector3(side * 0.012, 0.022, 0) + out * 0.112], [0.010, 0.001], BRASS if kind == Raider.Kind.CHIEF else STEEL, 6, "brass" if kind == Raider.Kind.CHIEF else "steel")


static func _forearm(kit: Kit, skin: Color, kind: int, side: float) -> void:
	var is_red := kind != VILLAGER
	var guard := IRON.lightened(0.05) if kind in [Raider.Kind.BRUTE, Raider.Kind.CHIEF] else DARK.lightened(0.10) if is_red else LEATHER
	var look := "iron" if kind in [Raider.Kind.BRUTE, Raider.Kind.CHIEF] else "leather"
	kit.turned([Vector2(0.040, -0.232), Vector2(0.044, -0.226), Vector2(0.048, -0.170), Vector2(0.0525, -0.105), Vector2(0.056, -0.092), Vector2(0.052, -0.082), Vector2(0.046, -0.088)], Vector3.ZERO, guard, Vector3.ZERO, 14, look)
	for i in 3:
		var up := -0.112 - i * 0.045
		kit.turned([Vector2(0.050 - i * 0.003, -0.006), Vector2(0.0545 - i * 0.003, 0.0), Vector2(0.050 - i * 0.003, 0.006)], Vector3(0, up, 0), ROPE if not is_red else BLOOD.lightened(0.08), Vector3(0.06 * (i - 1), 0, 0), 12, "cloth")
		if is_red and i < 2:
			for j in 4:
				var out := Vector3(cos(TAU * j / 4.0 + 0.5), 0, sin(TAU * j / 4.0 + 0.5))
				kit.tube([Vector3(0, up - 0.022, 0) + out * 0.046, Vector3(0, up - 0.022, 0) + out * 0.070], [0.0075, 0.001], STEEL, 5, "steel")
	# A hand, closed around whatever it holds.
	kit.tube([Vector3(0, -0.222, 0), Vector3(side * 0.004, -0.250, 0), Vector3(side * 0.012, -0.276, -0.001), Vector3(side * 0.018, -0.294, -0.002)], [0.034, 0.037, 0.043, 0.036], skin, 10, "skin", Vector2(1.0, 0.62), Vector3.RIGHT)
	for i in 4:
		var z := -0.0315 + i * 0.0205
		var thick := 0.0112 if i > 0 and i < 3 else 0.0102
		kit.tube([Vector3(side * 0.024, -0.282, z), Vector3(side * 0.030, -0.304, z), Vector3(side * 0.016, -0.326, z), Vector3(-side * 0.008, -0.328, z), Vector3(-side * 0.022, -0.312, z), Vector3(-side * 0.021, -0.294, z)], [thick * 1.1, thick * 1.12, thick, thick, thick * 0.92, thick * 0.66], skin.darkened(0.05 * (i % 2)), 7, "skin")
	kit.tube([Vector3(-side * 0.004, -0.252, -0.026), Vector3(-side * 0.020, -0.268, -0.040), Vector3(-side * 0.026, -0.292, -0.040), Vector3(-side * 0.018, -0.308, -0.034)], [0.015, 0.0135, 0.0115, 0.0085], skin, 8, "skin")


static func _shin(kit: Kit, kind: int) -> void:
	var is_red := kind != VILLAGER
	var leather := DARK.lightened(0.04) if is_red else LEATHER.darkened(0.12)
	# A tall boot with creases, and straps around it.
	kit.turned([Vector2(0.050, -0.440), Vector2(0.056, -0.410), Vector2(0.054, -0.385), Vector2(0.060, -0.365), Vector2(0.058, -0.335), Vector2(0.065, -0.290), Vector2(0.069, -0.225), Vector2(0.070, -0.190), Vector2(0.063, -0.188)], Vector3.ZERO, leather, Vector3.ZERO, 14, "leather")
	for up: float in [-0.350, -0.255]:
		var wide := 0.0625 if up < -0.3 else 0.0705
		kit.turned([Vector2(wide - 0.002, -0.011), Vector2(wide + 0.003, -0.007), Vector2(wide + 0.003, 0.007), Vector2(wide - 0.002, 0.011)], Vector3(0, up, 0), leather.darkened(0.35), Vector3(0.05, 0, 0), 14, "leather")
		kit.block(Vector3(0.020, 0.022, 0.008), Vector3(0.030, up, -wide * 0.93), BRASS, 0.003, Vector3(0, -0.45, 0), "brass")
	if kind in [Raider.Kind.BRUTE, Raider.Kind.CHIEF]:  # Plates down the front.
		for i in 3:
			kit.tube([Vector3(-0.050, -0.250 - i * 0.055, -0.044), Vector3(0, -0.244 - i * 0.055, -0.080), Vector3(0.050, -0.250 - i * 0.055, -0.044)], 0.034, IRON.lightened(0.04 * i), 5, "iron", Vector2(0.24, 1.0))
	if is_red and kind != Raider.Kind.THIEF:  # Fur at the top.
		for i in 14:
			var angle := TAU * i / 14.0
			kit.tube([_around(angle, 0.062, -0.172), _around(angle, 0.084, -0.196), _around(angle + 0.1, 0.082, -0.240)], [0.014, 0.018, 0.002], FUR.lightened(0.09 * (i % 3)), 5, "cloth")
	else:
		kit.turned([Vector2(0.066, -0.215), Vector2(0.076, -0.212), Vector2(0.079, -0.192), Vector2(0.074, -0.176), Vector2(0.064, -0.178)], Vector3.ZERO, leather.lightened(0.12), Vector3.ZERO, 14, "leather")
	if kind == VILLAGER:  # A patch on the knee, sewn on.
		kit.ball(0.0665, Vector3(0, -0.012, -0.004), Color(0.34, 0.27, 0.20), Vector3(0.70, 0.86, 1.02), 10, "cloth")


static func _foot(kit: Kit, kind: int) -> void:
	var leather := DARK.lightened(0.04) if kind != VILLAGER else LEATHER.darkened(0.12)
	kit.tube([Vector3(0, 0.020, 0.036), Vector3(0, 0.016, -0.015), Vector3(0, 0.002, -0.085), Vector3(0, -0.010, -0.140), Vector3(0, -0.018, -0.186)], [0.048, 0.060, 0.0585, 0.052, 0.022], leather, 12, "leather", Vector2(0.98, 0.95))
	kit.tube([Vector3(0, -0.040, 0.044), Vector3(0, -0.040, -0.010), Vector3(0, -0.040, -0.090), Vector3(0, -0.038, -0.150), Vector3(0, -0.034, -0.194)], [0.040, 0.049, 0.058, 0.052, 0.026], DARK.darkened(0.3), 12, "leather", Vector2(1.0, 0.20))
	kit.block(Vector3(0.076, 0.020, 0.052), Vector3(0, -0.041, 0.024), DARK.darkened(0.3), 0.004, Vector3.ZERO, "leather")
	kit.tube([Vector3(-0.058, -0.010, -0.030), Vector3(-0.040, 0.046, -0.036), Vector3(0, 0.064, -0.038), Vector3(0.040, 0.046, -0.036), Vector3(0.058, -0.010, -0.030)], 0.015, leather.darkened(0.35), 5, "leather", Vector2(1.0, 0.30))
	kit.block(Vector3(0.018, 0.020, 0.024), Vector3(0.052, 0.026, -0.036), BRASS if kind == VILLAGER else IRON.lightened(0.25), 0.003, Vector3(0, 0, -0.55), "brass" if kind == VILLAGER else "iron")
	if kind in [Raider.Kind.BRUTE, Raider.Kind.CHIEF]:
		kit.ball(0.054, Vector3(0, -0.010, -0.138), IRON.lightened(0.08), Vector3(1.04, 0.80, 1.05), 11, "iron")
