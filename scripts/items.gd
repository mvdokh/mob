class_name Items
## Everything you can find in a building. Some you keep and use yourself, some make your
## people better at their work, and the rest is used up right away.

enum Kind {
	SPEAR, AXE, PICKAXE, HAMMER, BOW, PISTOL, RIFLE, SHOTGUN,  ## In your hands, on keys 1 to 8.
	BOOTS, SPYGLASS,                                           ## Always on.
	HOES, AXES, HAMMERS, RIFLES,                               ## For your people.
	SUPPLIES, BULLETS, MEDKIT,                                 ## Used up.
	JETPACK, SWORD, BOMBS, LAUNCHER, ARMOR, SHIELDS,           ## Saved games count on the order, so new things go last.
}

## What you can hold, in the order of the keys that take it out.
const HANDS: Array[int] = [
	Kind.SPEAR, Kind.AXE, Kind.PICKAXE, Kind.HAMMER, Kind.BOW, Kind.PISTOL, Kind.RIFLE, Kind.SHOTGUN,
	Kind.SWORD, Kind.BOMBS, Kind.LAUNCHER,
]
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS]
const WORN: Array[int] = [Kind.BOOTS, Kind.SPYGLASS, Kind.JETPACK, Kind.ARMOR]
## The finest things, and which house has them, counting from the one closest to home.
const FINDS: Dictionary[int, int] = {1: Kind.JETPACK, 3: Kind.SWORD, 6: Kind.BOMBS, 8: Kind.ARMOR, 12: Kind.LAUNCHER, 14: Kind.SHIELDS}
## One of each lies somewhere on every land, the first ones closest to home.
const TREASURES: Array[int] = [
	Kind.PISTOL, Kind.AXE, Kind.HOES, Kind.BOOTS, Kind.RIFLES, Kind.SHOTGUN, Kind.HAMMER, Kind.BOW, Kind.AXES,
	Kind.RIFLES, Kind.SPYGLASS, Kind.RIFLE, Kind.PICKAXE, Kind.HAMMERS, Kind.RIFLES,
]
const EXTRAS: Array[int] = [Kind.SUPPLIES, Kind.BULLETS, Kind.SUPPLIES, Kind.MEDKIT]
const SUPPLIES_IN_CRATE := 15
const BULLETS_IN_BOX := 12
const RIFLES_IN_CRATE := 4

## Name, and what it's good for.
const WORDS := {
	Kind.SPEAR: ["Spear", ""],
	Kind.AXE: ["Axe", "Hits hard, chops trees for supplies"],
	Kind.PICKAXE: ["Pickaxe", "Breaks rocks for supplies"],
	Kind.HAMMER: ["Hammer", "Builds plots yourself"],
	Kind.BOW: ["Bow", "Never runs out"],
	Kind.PISTOL: ["Pistol", "Quick shots"],
	Kind.RIFLE: ["Rifle", "Far and strong"],
	Kind.SHOTGUN: ["Shotgun", "Hits a crowd up close"],
	Kind.BOOTS: ["Boots", "You run faster"],
	Kind.SPYGLASS: ["Spyglass", "Hold Z to look far"],
	Kind.HOES: ["Good hoes", "Farms grow half as much again"],
	Kind.AXES: ["Good axes", "Your people carry more home"],
	Kind.HAMMERS: ["Good hammers", "Your people build twice as fast"],
	Kind.RIFLES: ["Crate of rifles", "Four of your fighters can shoot"],
	Kind.SUPPLIES: ["Supplies", "+15"],
	Kind.BULLETS: ["Bullets", "+12"],
	Kind.MEDKIT: ["Medkit", "Heals everyone"],
	Kind.JETPACK: ["Jetpack", "Hold Space to fly"],
	Kind.SWORD: ["Sword", "Hits everyone in front of you"],
	Kind.BOMBS: ["Bombs", "The armory makes you more"],
	Kind.LAUNCHER: ["Rocket launcher", "Fires your bombs far away"],
	Kind.ARMOR: ["Armor", "Hits hurt you half as much"],
	Kind.SHIELDS: ["Crate of shields", "Your fighters get hurt less"],
}


static func title(kind: int) -> String:
	return WORDS[kind][0]


static func use(kind: int) -> String:
	return WORDS[kind][1]


static func is_held(kind: int) -> bool:
	return kind in HANDS


## You keep these. Everything else goes to your people.
static func is_for_you(kind: int) -> bool:
	return kind in HANDS or kind in WORN


static func is_gun(kind: int) -> bool:
	return kind in [Kind.PISTOL, Kind.RIFLE, Kind.SHOTGUN]


static func uses_bombs(kind: int) -> bool:
	return kind in [Kind.BOMBS, Kind.LAUNCHER]


## Builds a thing you can hold, pointing along -Z with your hand at the origin.
static func model(parent: Node3D, kind: int) -> Node3D:
	var thing := Node3D.new()
	parent.add_child(thing)
	var wood := Color(0.40, 0.27, 0.16)
	var dark := Color(0.17, 0.17, 0.19)
	var steel := Color(0.70, 0.73, 0.77)
	match kind:
		Kind.SPEAR:
			_rod(thing, 0.022, 0.018, 1.7, Vector3(0, 0, -0.35), wood)
			_rod(thing, 0.05, 0.0, 0.24, Vector3(0, 0, -1.32), steel)
		Kind.AXE:
			_rod(thing, 0.020, 0.024, 0.80, Vector3(0, 0, -0.26), wood)
			Shapes.box(thing, Vector3(0.035, 0.12, 0.10), Vector3(0, 0.02, -0.62), dark)
			Shapes.box(thing, Vector3(0.014, 0.10, 0.17), Vector3(0, 0.11, -0.62), steel)
		Kind.PICKAXE:
			_rod(thing, 0.020, 0.024, 0.85, Vector3(0, 0, -0.28), wood)
			for side: float in [-1.0, 1.0]:
				var tine := Shapes.cylinder(thing, 0.006, 0.030, 0.34, Vector3(0, side * 0.17, -0.66), steel)
				tine.rotation = Vector3(-0.22 if side > 0 else PI + 0.22, 0, 0)
		Kind.HAMMER:
			_rod(thing, 0.018, 0.022, 0.46, Vector3(0, 0, -0.14), wood)
			Shapes.box(thing, Vector3(0.07, 0.17, 0.075), Vector3(0, 0.01, -0.36), dark)
		Kind.BOW:
			for side: float in [-1.0, 1.0]:
				var low := Shapes.cylinder(thing, 0.014, 0.020, 0.34, Vector3(0, side * 0.16, -0.02), wood)
				low.rotation.x = side * 0.20 if side > 0 else PI + side * 0.20
				var high := Shapes.cylinder(thing, 0.007, 0.014, 0.34, Vector3(0, side * 0.46, 0.09), wood)
				high.rotation.x = side * 0.52 if side > 0 else PI + side * 0.52
			Shapes.cylinder(thing, 0.002, 0.002, 1.22, Vector3(0, 0, 0.175), Color(0.85, 0.82, 0.74))
			_rod(thing, 0.006, 0.006, 0.75, Vector3(0, 0.01, -0.18), Color(0.66, 0.54, 0.36))
			_rod(thing, 0.016, 0.0, 0.05, Vector3(0, 0.01, -0.575), steel)
		Kind.PISTOL:
			_rod(thing, 0.014, 0.014, 0.24, Vector3(0, 0.045, -0.20), dark)
			Shapes.box(thing, Vector3(0.034, 0.05, 0.16), Vector3(0, 0.035, -0.04), dark)
			Shapes.box(thing, Vector3(0.036, 0.13, 0.055), Vector3(0, -0.035, 0.025), wood).rotation.x = -0.30
			Shapes.box(thing, Vector3(0.012, 0.035, 0.02), Vector3(0, 0.075, 0.04), steel)
			Shapes.box(thing, Vector3(0.008, 0.015, 0.012), Vector3(0, 0.063, -0.31), steel)
		Kind.RIFLE:
			_long_gun(thing, 0.86, [0.0], wood, dark, steel)
		Kind.SHOTGUN:
			_long_gun(thing, 0.56, [-0.016, 0.016], Color(0.33, 0.19, 0.11), dark, steel)
		Kind.BOOTS:
			for side: float in [-0.08, 0.08]:
				Shapes.cylinder(thing, 0.055, 0.05, 0.22, Vector3(side, 0.15, 0.02), wood)
				Shapes.box(thing, Vector3(0.09, 0.07, 0.24), Vector3(side, 0.035, -0.04), dark)
		Kind.SPYGLASS:
			_rod(thing, 0.036, 0.030, 0.18, Vector3(0, 0, -0.18), Shapes.BRASS)
			_rod(thing, 0.028, 0.024, 0.18, Vector3(0, 0, 0.0), wood)
			_rod(thing, 0.026, 0.026, 0.02, Vector3(0, 0, 0.10), Shapes.BRASS)
		Kind.HOES, Kind.AXES, Kind.HAMMERS, Kind.RIFLES:
			_crate(thing, Vector3(0.95, 0.32, 0.5), kind == Kind.RIFLES)
			var inside: int = {Kind.HOES: Kind.SPEAR, Kind.AXES: Kind.AXE, Kind.HAMMERS: Kind.HAMMER, Kind.RIFLES: Kind.RIFLE}[kind]
			for i in 3:
				var tool := model(thing, inside)
				tool.scale = Vector3.ONE * (0.55 if kind == Kind.HOES else 0.85)
				tool.position = Vector3(-0.30 if kind == Kind.RIFLES else -0.2, 0.34 + 0.02 * i, (i - 1) * 0.14)
				tool.rotation = Vector3(0, -PI / 2.0 + 0.08 * (i - 1), PI / 2.0)
		Kind.SUPPLIES:
			for at: Vector3 in [Vector3(-0.17, 0, 0), Vector3(0.18, 0, 0.05), Vector3(0.02, 0, -0.24)]:
				Shapes.cylinder(thing, 0.10, 0.18, 0.34, at + Vector3.UP * 0.17, Color(0.66, 0.54, 0.36))
				Shapes.cylinder(thing, 0.07, 0.04, 0.09, at + Vector3.UP * 0.38, Color(0.58, 0.46, 0.30))
		Kind.BULLETS:
			_crate(thing, Vector3(0.30, 0.16, 0.20), true)
			for i in 6:
				Shapes.cylinder(thing, 0.010, 0.014, 0.09, Vector3((i % 3 - 1) * 0.07, 0.19, (i / 3) * 0.07 - 0.035), Color(0.80, 0.62, 0.25))
		Kind.MEDKIT:
			Shapes.box(thing, Vector3(0.36, 0.22, 0.20), Vector3(0, 0.11, 0), Color(0.86, 0.84, 0.78))
			Shapes.box(thing, Vector3(0.15, 0.045, 0.205), Vector3(0, 0.11, 0), Color(0.78, 0.13, 0.12))
			Shapes.box(thing, Vector3(0.045, 0.15, 0.205), Vector3(0, 0.11, 0), Color(0.78, 0.13, 0.12))
		Kind.JETPACK:
			for side: float in [-0.13, 0.13]:
				Shapes.cylinder(thing, 0.105, 0.105, 0.46, Vector3(side, 0.40, 0), steel)
				Shapes.cylinder(thing, 0.03, 0.105, 0.10, Vector3(side, 0.68, 0), Color(0.70, 0.22, 0.15))
				Shapes.cylinder(thing, 0.05, 0.03, 0.06, Vector3(side, 0.14, 0), dark)
				Shapes.cylinder(thing, 0.045, 0.095, 0.13, Vector3(side, 0.07, 0), dark)
				for up: float in [0.27, 0.52]:
					Shapes.cylinder(thing, 0.110, 0.110, 0.03, Vector3(side, up, 0), Shapes.BRASS)
				Shapes.box(thing, Vector3(0.045, 0.52, 0.02), Vector3(side * 0.8, 0.42, 0.13), wood)
			Shapes.box(thing, Vector3(0.16, 0.30, 0.10), Vector3(0, 0.40, 0), dark)
			Shapes.cylinder(thing, 0.045, 0.045, 0.02, Vector3(0, 0.47, -0.06), Color(0.86, 0.83, 0.75)).rotation.x = PI / 2.0
		Kind.SWORD:
			_rod(thing, 0.016, 0.016, 0.17, Vector3(0, 0, 0.0), wood)
			Shapes.box(thing, Vector3(0.05, 0.20, 0.035), Vector3(0, 0, -0.10), Shapes.BRASS)
			Shapes.box(thing, Vector3(0.012, 0.052, 0.78), Vector3(0, 0, -0.50), steel)
			Shapes.box(thing, Vector3(0.018, 0.016, 0.66), Vector3(0, 0, -0.45), steel.darkened(0.25))
			Shapes.box(thing, Vector3(0.011, 0.037, 0.037), Vector3(0, 0, -0.89), steel).rotation.x = PI / 4.0
			Shapes.cylinder(thing, 0.026, 0.026, 0.04, Vector3(0, 0, 0.10), Shapes.BRASS).rotation.x = PI / 2.0
		Kind.BOMBS:
			var ball := SphereMesh.new()
			ball.radius = 0.095
			ball.height = 0.19
			ball.radial_segments = 20
			ball.rings = 10
			Shapes.add(thing, ball, Vector3(0, 0.04, -0.03), Shapes.material(dark))
			Shapes.cylinder(thing, 0.028, 0.032, 0.035, Vector3(0, 0.145, -0.03), steel)
			Shapes.cylinder(thing, 0.007, 0.007, 0.07, Vector3(0.012, 0.19, -0.03), Color(0.72, 0.62, 0.44)).rotation.z = -0.4
			Shapes.cylinder(thing, 0.012, 0.012, 0.02, Vector3(0.028, 0.225, -0.03), Color(1.0, 0.62, 0.20), true)
		Kind.LAUNCHER:
			_rod(thing, 0.062, 0.062, 0.95, Vector3(0, 0.05, -0.12), Color(0.33, 0.37, 0.27))
			_rod(thing, 0.062, 0.085, 0.10, Vector3(0, 0.05, -0.63), dark)
			_rod(thing, 0.090, 0.062, 0.10, Vector3(0, 0.05, 0.39), dark)
			for z: float in [-0.36, 0.10]:
				_rod(thing, 0.067, 0.067, 0.03, Vector3(0, 0.05, z), Shapes.BRASS)
			Shapes.box(thing, Vector3(0.034, 0.12, 0.045), Vector3(0, -0.06, 0.0), wood).rotation.x = -0.25
			Shapes.box(thing, Vector3(0.034, 0.10, 0.045), Vector3(0, -0.05, -0.32), wood)
			Shapes.box(thing, Vector3(0.012, 0.08, 0.012), Vector3(0, 0.14, -0.40), dark)
		Kind.ARMOR:
			Shapes.cylinder(thing, 0.20, 0.17, 0.30, Vector3(0, 0.30, 0), steel).scale.z = 0.68
			Shapes.cylinder(thing, 0.17, 0.19, 0.16, Vector3(0, 0.08, 0), steel.darkened(0.12)).scale.z = 0.70
			for side: float in [-1.0, 1.0]:
				Shapes.cylinder(thing, 0.05, 0.10, 0.10, Vector3(side * 0.22, 0.45, 0), steel)
				Shapes.box(thing, Vector3(0.05, 0.03, 0.26), Vector3(side * 0.11, 0.46, 0), wood)
			Shapes.box(thing, Vector3(0.03, 0.28, 0.02), Vector3(0, 0.30, -0.135), Shapes.BRASS)
		Kind.SHIELDS:
			_crate(thing, Vector3(0.95, 0.32, 0.5), false)
			for i in 4:
				var disc := Shapes.cylinder(thing, 0.25, 0.25, 0.04, Vector3(-0.27 + i * 0.18, 0.38, 0), [Color(0.26, 0.44, 0.66), Shapes.BRASS][i % 2])
				disc.rotation.z = PI / 2.0 - 0.12
				Shapes.cylinder(thing, 0.07, 0.07, 0.08, disc.position, steel).rotation.z = PI / 2.0 - 0.12
	return thing


static func _long_gun(thing: Node3D, barrel: float, barrels: Array, wood: Color, dark: Color, steel: Color) -> void:
	for x: float in barrels:
		_rod(thing, 0.015, 0.014, barrel, Vector3(x, 0.05, -0.10 - barrel / 2.0), dark)
	Shapes.box(thing, Vector3(0.042, 0.045, barrel * 0.62), Vector3(0, 0.022, -0.10 - barrel * 0.31), wood)
	Shapes.box(thing, Vector3(0.044, 0.075, 0.20), Vector3(0, 0.035, -0.03), dark)
	Shapes.box(thing, Vector3(0.040, 0.075, 0.15), Vector3(0, 0.0, 0.13), wood).rotation.x = -0.22
	Shapes.box(thing, Vector3(0.042, 0.13, 0.22), Vector3(0, -0.045, 0.29), wood).rotation.x = -0.10
	Shapes.box(thing, Vector3(0.012, 0.03, 0.02), Vector3(0.03, 0.075, 0.03), steel)
	Shapes.box(thing, Vector3(0.008, 0.018, 0.012), Vector3(0, 0.072, -0.08 - barrel), steel)


static func _rod(parent: Node3D, near: float, far: float, length: float, middle: Vector3, color: Color) -> void:
	Shapes.cylinder(parent, far, near, length, middle, color).rotation.x = -PI / 2.0


static func _crate(parent: Node3D, size: Vector3, is_dark: bool) -> void:
	var plank := Color(0.36, 0.28, 0.18) if is_dark else Color(0.55, 0.42, 0.26)
	Shapes.box(parent, Vector3(size.x, 0.03, size.z), Vector3(0, 0.015, 0), plank)
	for side: float in [-0.5, 0.5]:
		Shapes.box(parent, Vector3(size.x, size.y, 0.03), Vector3(0, size.y / 2.0, side * size.z), plank)
		Shapes.box(parent, Vector3(0.03, size.y, size.z), Vector3(side * size.x, size.y / 2.0, 0), plank.darkened(0.12))
