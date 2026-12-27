class_name Site
extends Node3D
## Everything on the land that can be used or fought over: your supplies and home
## stations, the fires out in the land, and the rival's camp.

const START_SUPPLIES := 20
const WOOD_DISCOUNT := 0.6
const HOME_ROOM := 12              ## People you can house before holding any other fire.
const GATHER_NEAR := 24.0
const GATHER_FAR := 75.0
const GATHER_SPOTS := 24
const PEOPLE_PER_HUT := 2

@export var world: World

var supplies := START_SUPPLIES
var beacon: Beacon
var stronghold: Stronghold
var outposts: Array[Outpost] = []  ## Every fire except the two homes.
var gather_spots: Array[Vector3] = []  ## Trees and rocks close enough to fetch from.
var _huts: Array[Node3D] = []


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
	stronghold = Stronghold.new()
	stronghold.name = "Stronghold"
	stronghold.position = world.plan.rival
	add_child(stronghold)
	stations.append(stronghold)
	for at in world.plan.huts:
		_add_hut(at)
	_find_gather_spots()
	world.build_navigation(stations)


func _make(kind: String) -> Station:
	var station: Station
	match kind:
		"beacon":
			station = Beacon.new()
			_set_up(station, "Your fire", 2, 0, Vector3(2.6, 3.2, 2.6), true)
		"farm":
			station = Farm.new()
			_set_up(station, "Farm", 3, 0, Vector3(6, 0.9, 5), false)
		"armory":
			station = Armory.new()
			_set_up(station, "Spears", 3, 0, Vector3(2.8, 2.2, 1.2), true)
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


## Your fires, not counting home.
func lit_outposts() -> Array[Outpost]:
	return outposts.filter(func(o: Outpost) -> bool: return o.is_lit())


func red_fires() -> Array[Outpost]:
	var result: Array[Outpost] = outposts.filter(func(o: Outpost) -> bool: return o.red)
	if stronghold.red:
		result.append(stronghold)
	return result


## How many people you can house: some at home, and a few more for each fire you hold.
func room() -> int:
	return mini(Squad.MAX_PEOPLE, HOME_ROOM + lit_outposts().size() * Outpost.ROOM)


## Your home's biome gives you its benefit for free. Lit outposts add theirs.
func has_perk(biome: WorldPlan.Biome) -> bool:
	if world.plan.home_biome() == biome:
		return true
	return outposts.any(func(o: Outpost) -> bool: return o.biome == biome and o.is_lit())


func build_factor() -> float:
	return WOOD_DISCOUNT if has_perk(WorldPlan.Biome.FOREST) else 1.0


## What raiders go for. Once every other fire is out, that's still home.
func nearest_fire(from: Vector3) -> Beacon:
	var best := beacon
	for o in outposts:
		if o.is_lit() and o.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from):
			best = o
	return best


func nearest_red_fire(from: Vector3, within := INF) -> Outpost:
	return _nearest(red_fires(), from, within)


func nearest_cold_fire(from: Vector3, within := INF) -> Outpost:
	return _nearest(outposts.filter(func(o: Outpost) -> bool: return o.is_cold()), from, within)


func _nearest(fires: Array[Outpost], from: Vector3, within: float) -> Outpost:
	var best: Outpost = null
	for o in fires:
		var distance := o.global_position.distance_to(from)
		if distance < within:
			best = o
			within = distance
	return best


## Your village grows with your people.
func show_huts(people: int) -> void:
	for i in _huts.size():
		var wanted := people > (i + 1) * PEOPLE_PER_HUT + 3
		if wanted and not _huts[i].visible:
			_huts[i].visible = true
			_huts[i].scale = Vector3.ONE * 0.05
			_huts[i].create_tween().tween_property(_huts[i], "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_hut(at: Vector3) -> void:
	var hut := Node3D.new()
	hut.position = at
	hut.rotation.y = atan2(at.x, at.z)  # The door faces your fire.
	add_child(hut)
	Shapes.cylinder(hut, 1.25, 1.3, 1.3, Vector3(0, 0.65, 0), Color(0.72, 0.65, 0.53))
	Shapes.cylinder(hut, 0.1, 1.75, 1.3, Vector3(0, 1.9, 0), Color(0.58, 0.45, 0.28))
	Shapes.box(hut, Vector3(0.7, 1.0, 0.2), Vector3(0, 0.5, -1.2), Color(0.28, 0.21, 0.16))
	for turn: float in [-1.15, 1.15]:
		var window := Shapes.window(hut, Vector3(0.42, 0.38, 0.08), Vector3(sin(turn), 0, -cos(turn)) * 1.27 + Vector3.UP * 0.82)
		window.rotation.y = -turn
	Torch.post(hut, Vector3(0.85, 0, -1.35))
	Shapes.body(hut, World.HUT_SIZE, Station.SOLID_LAYER)
	hut.visible = false
	_huts.append(hut)


func _find_gather_spots() -> void:
	var found: Array[Vector3] = []
	for at: Vector3 in Array(world.plan.trees) + Array(world.plan.rocks):
		var distance := Vector2(at.x, at.z).length()
		if distance > GATHER_NEAR and distance < GATHER_FAR and world.plan.is_direct(at):
			found.append(at)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length_squared() < b.length_squared())
	for at in found:
		if gather_spots.size() == GATHER_SPOTS:
			return
		if gather_spots.all(func(other: Vector3) -> bool: return other.distance_to(at) > 4.0):
			gather_spots.append(at)
