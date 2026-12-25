class_name Site
extends Node3D
## Everything you own: supplies, the home stations, and the outposts out in the land.

const START_SUPPLIES := 20
const WOOD_DISCOUNT := 0.6
const HOME_ROOM := 6               ## People you can house before lighting any outposts.

@export var world: World

var supplies := START_SUPPLIES
var beacon: Beacon
var outposts: Array[Outpost] = []


func _ready() -> void:
	var stations: Array[Station] = []
	for entry in world.plan.stations:
		var station := _make(entry.kind)
		station.name = entry.name
		station.built = entry.built
		station.position = entry.at
		add_child(station)
		stations.append(station)
	beacon = $Beacon
	for entry in world.plan.outposts:
		var outpost := Outpost.new()
		outpost.biome = entry.biome
		outpost.position = entry.at
		add_child(outpost)
		outposts.append(outpost)
		stations.append(outpost)
	world.build_navigation(stations)


func _make(kind: String) -> Station:
	var station: Station
	match kind:
		"beacon":
			station = Beacon.new()
			_set_up(station, "Beacon", 2, 0, Vector3(2.6, 3.2, 2.6), true)
		"farm":
			station = Farm.new()
			_set_up(station, "Farm", 2, 15, Vector3(6, 0.9, 5), false)
		"armory":
			station = Armory.new()
			_set_up(station, "Armory", 3, 0, Vector3(2.8, 2.2, 1.2), true)
		"tower":
			station = Watchtower.new()
			_set_up(station, "Watchtower", 1, 20, Vector3(2.4, 4.6, 2.4), true)
	return station


func _set_up(station: Station, title: String, slots: int, cost: int, size: Vector3, solid: bool) -> void:
	station.title = title
	station.slots = slots
	station.cost = cost
	station.size = size
	station.solid = solid


func earn(amount: int) -> void:
	supplies += amount


## Pays and returns true, or returns false and takes nothing.
func spend(amount: int) -> bool:
	if supplies < amount:
		return false
	supplies -= amount
	return true


## How many people you can house: some at home, and one more for each lit outpost.
func room() -> int:
	var lit := outposts.filter(func(o: Outpost) -> bool: return o.is_lit()).size()
	return mini(Squad.MAX_PEOPLE, HOME_ROOM + lit)


## Your home's biome gives you its benefit for free. Lit outposts add theirs.
func has_perk(biome: WorldPlan.Biome) -> bool:
	if world.plan.home_biome() == biome:
		return true
	return outposts.any(func(o: Outpost) -> bool: return o.biome == biome and o.is_lit())


func build_factor() -> float:
	return WOOD_DISCOUNT if has_perk(WorldPlan.Biome.FOREST) else 1.0


## What raiders go for. Once every fire is out, that's still home.
func nearest_fire(from: Vector3) -> Beacon:
	var best := beacon
	for o in outposts:
		if o.is_lit() and o.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from):
			best = o
	return best
