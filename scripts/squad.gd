class_name Squad
extends Node3D
## Owns your people: who is selected, what you tell them, and where each one stands.
## Orders go to whoever is selected unless you pass someone else.

signal roster_changed
signal lost(worker: Worker)

const SPACING := 1.7
const FOLLOW_DISTANCE := 3.0
const MAX_PEOPLE := 80
const SPEAR_DAMAGE := 3
const SHARP_DAMAGE := 4
const RALLY_RADIUS := 12.0     ## People this close to you fight faster.
const REFORM_DISTANCE := 1.0   ## How far you walk before followers re-form behind you.
const WARMTH := 12.0           ## Wounds heal faster this close to your fire.

@export var leader: Node3D
@export var world: World
@export var site: Site
@export var worker_scene: PackedScene

var workers: Array[Worker] = []
var _anchor := Vector3.ZERO           ## Where you were when followers last formed up.
var _heading := Vector3.FORWARD       ## The way you last walked, not the way you're looking.


func _ready() -> void:
	for child in get_children():
		if child is Worker:
			_enlist(child)
			child.face(leader.global_position)
	_anchor = leader.global_position


# --- Who ---

func selection() -> Array[Worker]:
	return workers.filter(func(w: Worker) -> bool: return w.selected)


func fighters() -> Array[Worker]:
	return workers.filter(func(w: Worker) -> bool: return w.armed)


func settle(point: Vector3, exact := false) -> Worker:
	var worker: Worker = worker_scene.instantiate()
	worker.position = point if exact else world.walkable_point(point)
	add_child(worker)
	_enlist(worker)
	return worker


## Nobody is left. Only for putting a saved game's people in their place.
func empty_out() -> void:
	for w in workers:
		w.died.disconnect(_on_worker_died)
		remove_child(w)
		w.queue_free()
	workers.clear()


## Pays for someone new, who walks out from your fire. Null if there's no room or not
## enough supplies.
func call_person() -> Worker:
	if workers.size() >= site.room() or not site.spend(site.person_price()):
		return null
	var angle := randf() * TAU
	return settle(site.beacon.global_position + Vector3(sin(angle), 0, cos(angle)) * 3.0)


func toggle(worker: Worker) -> void:
	worker.selected = not worker.selected


## The mob is everyone.
func toggle_mob() -> void:
	_toggle_group(workers)


func toggle_fighters() -> void:
	_toggle_group(fighters())


func is_selected(group: Array[Worker]) -> bool:
	return not group.is_empty() and selection() == group


## Selects exactly this group, or nobody if they already are.
func _toggle_group(group: Array[Worker]) -> void:
	var drop := is_selected(group)
	for w in workers:
		w.selected = not drop and w in group


## The best person for a job when you haven't picked anyone: close by, and not busy with
## something that matters more.
func volunteer(station: Station) -> Worker:
	var best: Worker = null
	var best_score := INF
	for w in workers:
		if not station.accepts(w) or w.perched or (w.station and not w.station is Farm):
			continue
		var score := w.global_position.distance_to(station.global_position)
		if w.station is Farm:
			score += 25.0
		if w.armed:
			score += 1000.0  # Fighters, and people doing what you told them, only if there's nobody else.
		if not w.auto:
			score += 2000.0
		if score < best_score:
			best = w
			best_score = score
	return best


# --- Orders ---

## Puts people to work at `station`. Anyone who doesn't fit stands guard beside it instead,
## and so do fighters, who only light fires.
func order_station(station: Station, who := selection()) -> void:
	var guards: Array[Worker] = []
	var free := station.free_slots()
	who.sort_custom(func(a: Worker, b: Worker) -> bool:
		if a.armed != b.armed:
			return b.armed  # Let the fighters do the guarding.
		return a.global_position.distance_squared_to(station.global_position) < b.global_position.distance_squared_to(station.global_position))
	for w in who:
		if w.station == station:
			w.auto = false
		elif station.accepts(w) and free > 0:
			free -= 1
			w.auto = false
			station.assign(w)
			w.acknowledge()
		else:
			guards.append(w)
	if not guards.is_empty():
		_send(guards, spots_around(station.global_position, guards.size(), station.radius() + 1.5))


func order_go(point: Vector3, who := selection()) -> void:
	_send(who, spots_around(point, who.size()))


func order_attack(prey: Node3D, who := selection()) -> void:
	for w in who:
		w.auto = false
		w.attack(prey)
		w.acknowledge()


func order_follow(who := selection()) -> void:
	for w in who:
		w.auto = false
		w.follow()
		w.acknowledge()
	_gather_in_front()


## Back to finding their own work.
func order_free(who := selection()) -> void:
	for w in who:
		w.dismiss()
		w.acknowledge()


func _send(group: Array[Worker], spots: Array[Vector3]) -> void:
	var assigned := match_nearest(group, spots)
	for w: Worker in assigned:
		w.auto = false
		w.go_to(assigned[w])
		w.acknowledge()


# --- Keeping track ---

func _enlist(worker: Worker) -> void:
	worker.site = site
	workers.append(worker)
	worker.died.connect(_on_worker_died)
	site.show_huts(workers.size())
	roster_changed.emit()


func _on_worker_died(unit: Unit) -> void:
	workers.erase(unit)
	if unit.has_rifle:
		site.rifles += 1  # Someone else can have it.
	roster_changed.emit()
	lost.emit(unit)


func _physics_process(_delta: float) -> void:
	var herbs := site.has_perk(WorldPlan.Biome.MARSH)
	var spear := SHARP_DAMAGE if site.has_perk(WorldPlan.Biome.HIGHLANDS) else SPEAR_DAMAGE
	var fire := site.beacon.global_position
	for w in workers:
		w.heals_fast = herbs or w.global_position.distance_squared_to(fire) < WARMTH * WARMTH
		w.rallied = w.global_position.distance_squared_to(leader.global_position) < RALLY_RADIUS * RALLY_RADIUS
		if w.armed:
			w.damage = spear
	var moved := leader.global_position - _anchor
	moved.y = 0
	if moved.length() >= REFORM_DISTANCE:
		_heading = moved.normalized()
		_anchor = leader.global_position
		_form_up()


## Called while you stand still: followers come to you and stop on the side they came
## from, instead of running around behind you. Walking off re-forms them as usual.
func _gather_in_front() -> void:
	var followers := _followers()
	if followers.is_empty():
		return
	var center := Vector3.ZERO
	for w: Worker in followers:
		center += w.global_position / followers.size()
	var toward_leader := leader.global_position - center
	toward_leader.y = 0
	if toward_leader.length() > 0.5:
		_heading = toward_leader.normalized()
	_anchor = leader.global_position
	_form_up()


func _followers() -> Array[Worker]:
	return workers.filter(func(w: Worker) -> bool: return w.order == Worker.Order.FOLLOW)


## Lines followers up behind you, relative to where you're walking. Looking around
## doesn't move them, so you can stop, turn, and give them orders.
func _form_up() -> void:
	var followers := _followers()
	if followers.is_empty():
		return
	var right := _heading.cross(Vector3.UP)
	var columns := 3 if followers.size() <= 9 else 6
	var spots: Array[Vector3] = []
	for i in followers.size():
		@warning_ignore("integer_division")
		var row := i / columns
		var in_row := mini(columns, followers.size() - row * columns)
		var column := i % columns - (in_row - 1) / 2.0
		var spot := _anchor - _heading * (FOLLOW_DISTANCE + row * SPACING) + right * column * SPACING
		spots.append(world.walkable_point(spot))
	var assigned := match_nearest(followers, spots)
	for w: Worker in assigned:
		w.target = assigned[w]


## One spot in the middle, one ring for a few people, and more rings inside it for a crowd.
func spots_around(center: Vector3, count: int, min_radius := 0.0) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if count == 1 and min_radius == 0.0:
		spots.append(world.walkable_point(center))
		return spots
	var radius := min_radius
	if min_radius == 0.0:
		radius = SPACING / (2.0 * sin(PI / count)) if count <= 6 else SPACING
	while spots.size() < count:
		var fits := maxi(1, floori(TAU * radius / SPACING + 0.05))
		var here := mini(fits, count - spots.size())
		if min_radius == 0.0 and count <= 6:
			here = count
		for i in here:
			var angle := TAU * i / here
			spots.append(world.walkable_point(center + Vector3(sin(angle), 0, cos(angle)) * radius))
		radius += SPACING
	return spots


## Gives each spot to the closest unassigned worker, so paths rarely cross.
func match_nearest(group: Array[Worker], spots: Array[Vector3]) -> Dictionary[Worker, Vector3]:
	var result: Dictionary[Worker, Vector3] = {}
	var free := group.duplicate()
	for spot in spots:
		var best: Worker = free[0]
		for w: Worker in free:
			if w.global_position.distance_squared_to(spot) < best.global_position.distance_squared_to(spot):
				best = w
		result[best] = spot
		free.erase(best)
	return result
