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


## Builds a thing you can hold, pointing along -Z with your hand at the origin. How it looks is
## in item_plans.gd.
static func model(parent: Node3D, kind: int) -> Node3D:
	var thing := Node3D.new()
	parent.add_child(thing)
	Kit.show(thing, ItemPlans.item(kind))
	return thing
