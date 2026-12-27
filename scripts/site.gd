class_name Site
extends Node3D
## Everything on the land that can be used or fought over: your supplies and home
## stations, the fires out in the land, and the rival's camps.

signal found(item: int)

const START_SUPPLIES := 20
const WOOD_DISCOUNT := 0.6
const HOME_ROOM := 20              ## People you can house before holding any other fire.
const GATHER_NEAR := 31.0
const GATHER_FAR := 95.0
const GATHER_SPOTS := 44
const PEOPLE_PER_HUT := 4
const FIRST_PEOPLE := 6            ## You start with these, before anyone gets dearer.
const PEOPLE_PER_EXTRA := 3        ## People get this much dearer: one more supply for this many.

@export var world: World

var supplies := START_SUPPLIES
var beacon: Beacon
var camps: Array[Stronghold] = []  ## The red camps, nearest first. Beat them all and you win.
var outposts: Array[Outpost] = []  ## Every fire that isn't a home or a red camp.
var fires: Array[Outpost] = []     ## Both of those together.
var buildings: Array[Building] = []
## What your people have found, for everyone to use.
var tools := {}
var rifles := 0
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
	for i in world.plan.rivals.size():
		var camp := Stronghold.new()
		camp.name = "Camp%d" % (i + 1)
		camp.set_level(i)
		camp.biome = world.plan.biome_at(world.plan.rivals[i].x, world.plan.rivals[i].z)
		camp.position = world.plan.rivals[i]
		add_child(camp)
		camps.append(camp)
	fires.assign(outposts + (camps as Array[Outpost]))
	stations.append_array(fires)
	for entry in world.plan.buildings:
		var building := Building.new()
		building.setup(entry)
		add_child(building)
		buildings.append(building)
		stations.append(building)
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


## Something useful to everyone was found.
func collect(item: int, at: Vector3) -> void:
	match item:
		Items.Kind.SUPPLIES:
			earn(Items.SUPPLIES_IN_CRATE)
			Shapes.popup(self, "+%d" % Items.SUPPLIES_IN_CRATE, at + Vector3.UP * 2.0, Worker.ACCENT)
		Items.Kind.BULLETS:
			_you().bullets += Items.BULLETS_IN_BOX
		Items.Kind.MEDKIT:
			_you().heal()
			for w: Worker in get_tree().get_nodes_in_group(&"workers"):
				w.health = w.max_health
		Items.Kind.RIFLES:
			rifles += Items.RIFLES_IN_CRATE
		_:
			tools[item] = true
	found.emit(item)


func has_tools(item: int) -> bool:
	return tools.has(item)


## The nearest house with something only you can use, away from red fires and no farther
## than `reach` from one of yours.
func nearest_gift(from: Vector3, reach := INF) -> Building:
	var best: Building = null
	var closest := INF
	for house in buildings:
		var distance := house.global_position.distance_to(from)
		if distance < closest and house.has_gift() and from_yours(house.global_position) < reach and not nearest_red_fire(house.global_position, 40.0):
			best = house
			closest = distance
	return best


## How far a place is from the closest of your fires.
func from_yours(at: Vector3) -> float:
	return nearest_fire(at).global_position.distance_to(at)


func _you() -> Player:
	return get_tree().get_first_node_in_group(&"player")


## Your fires, not counting home.
func lit_outposts() -> Array[Outpost]:
	return fires.filter(func(o: Outpost) -> bool: return o.is_lit())


func red_fires() -> Array[Outpost]:
	return fires.filter(func(o: Outpost) -> bool: return o.red)


## The camps you still have to beat, nearest first.
func red_camps() -> Array[Stronghold]:
	return camps.filter(func(c: Stronghold) -> bool: return c.red)


func nearest_camp(from: Vector3) -> Stronghold:
	var best: Stronghold = null
	for camp in red_camps():
		if not best or camp.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from):
			best = camp
	return best


## What someone new costs. More for every few people you already have.
func person_price() -> int:
	@warning_ignore("integer_division")
	return Beacon.SETTLER_COST + maxi(0, get_tree().get_nodes_in_group(&"workers").size() - FIRST_PEOPLE) / PEOPLE_PER_EXTRA


## How many people you can house: some at home, and a few more for each fire you hold.
func room() -> int:
	var total := HOME_ROOM
	for o in lit_outposts():
		total += o.room
	return mini(Squad.MAX_PEOPLE, total)


## Your home's biome gives you its benefit for free. Lit outposts add theirs.
func has_perk(biome: WorldPlan.Biome) -> bool:
	if world.plan.home_biome() == biome:
		return true
	return fires.any(func(o: Outpost) -> bool: return o.biome == biome and o.is_lit())


func build_factor() -> float:
	return WOOD_DISCOUNT if has_perk(WorldPlan.Biome.FOREST) else 1.0


## What raiders go for. Once every other fire is out, that's still home.
func nearest_fire(from: Vector3) -> Beacon:
	var best := beacon
	for o in fires:
		if o.is_lit() and o.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from):
			best = o
	return best


func nearest_red_fire(from: Vector3, within := INF) -> Outpost:
	return _nearest(red_fires(), from, within)


func nearest_cold_fire(from: Vector3, within := INF) -> Outpost:
	return _nearest(fires.filter(func(o: Outpost) -> bool: return o.is_cold()), from, within)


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
		var wanted := people > i * PEOPLE_PER_HUT + 5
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
