class_name Squad
extends Node3D
## Owns the workers: who is selected, what they're told, and where each one stands.

signal selection_changed
signal roster_changed
signal lost(worker: Worker)

const SPACING := 1.7
const FOLLOW_DISTANCE := 3.0
const FOLLOW_COLUMNS := 3
const MAX_PEOPLE := 9              ## One for each number key.
const RALLY_RADIUS := 10.0     ## People this close to you fight faster.
const REFORM_DISTANCE := 1.0  ## How far you walk before followers re-form behind you.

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


func selection() -> Array[Worker]:
	return workers.filter(func(w: Worker) -> bool: return w.selected)


## Adds a new person at `point`, using the lowest free number.
func settle(point: Vector3) -> Worker:
	var taken := workers.map(func(w: Worker) -> int: return w.number)
	var number := 1
	while number in taken:
		number += 1
	var worker: Worker = worker_scene.instantiate()
	worker.number = number
	worker.position = world.walkable_point(point)
	add_child(worker)
	_enlist(worker)
	return worker


func toggle(worker: Worker) -> void:
	worker.selected = not worker.selected
	selection_changed.emit()


func is_mob_selected() -> bool:
	return not workers.is_empty() and selection().size() == workers.size()


## The mob is everyone. Selects them all, or nobody if they already are.
func toggle_mob() -> void:
	var select := not is_mob_selected()
	for w in workers:
		w.selected = select
	selection_changed.emit()


## Selects exactly the people with spears.
func select_armed() -> void:
	for w in workers:
		w.selected = w.armed
	selection_changed.emit()


## Puts the selected people to work at `station`. Anyone who doesn't fit, or carries a
## spear, stands guard beside it instead.
func order_station(station: Station) -> void:
	var chosen := selection()
	if chosen.is_empty():
		return
	var guards: Array[Worker] = []
	var free := station.free_slots()
	chosen.sort_custom(func(a: Worker, b: Worker) -> bool:
		return a.global_position.distance_squared_to(station.global_position) < b.global_position.distance_squared_to(station.global_position))
	for w in chosen:
		if w.station == station:
			continue  # Already on it.
		elif station.accepts(w) and free > 0:
			free -= 1
			station.assign(w)
		else:
			guards.append(w)
	if not guards.is_empty():
		_send(guards, _ring_of_spots(station.global_position, guards.size(), station.radius() + 1.5))


func order_go(point: Vector3) -> void:
	var chosen := selection()
	if chosen.is_empty():
		return
	_send(chosen, _ring_of_spots(point, chosen.size()))


func order_attack(raider: Unit) -> void:
	for w in selection():
		w.attack(raider)


func order_follow() -> void:
	var chosen := selection()
	if chosen.is_empty():
		return
	for w in chosen:
		w.follow()
	_gather_in_front()


func order_hold() -> void:
	var chosen := selection()
	if chosen.is_empty():
		return
	for w in chosen:
		w.hold()


func _enlist(worker: Worker) -> void:
	workers.append(worker)
	workers.sort_custom(func(a: Worker, b: Worker) -> bool: return a.number < b.number)
	worker.died.connect(_on_worker_died)
	roster_changed.emit()


func _on_worker_died(unit: Unit) -> void:
	workers.erase(unit)
	roster_changed.emit()
	lost.emit(unit)


func _send(group: Array[Worker], spots: Array[Vector3]) -> void:
	var assigned := _match_nearest(group, spots)
	for w: Worker in assigned:
		w.go_to(assigned[w])


func _physics_process(_delta: float) -> void:
	var herbs := site.has_perk(WorldPlan.Biome.MARSH)
	for w in workers:
		w.heals_fast = herbs
		w.rallied = w.global_position.distance_to(leader.global_position) < RALLY_RADIUS
	var moved := leader.global_position - _anchor
	moved.y = 0
	if moved.length() >= REFORM_DISTANCE:
		_heading = moved.normalized()
		_anchor = leader.global_position
		_form_up()


## Called while you stand still: followers come to you and stop on the side they came
## from, instead of running around behind you. Walking off re-forms them as usual.
func _gather_in_front() -> void:
	var followers := workers.filter(func(w: Worker) -> bool: return w.order == Worker.Order.FOLLOW)
	var center := Vector3.ZERO
	for w: Worker in followers:
		center += w.global_position / followers.size()
	var toward_leader := leader.global_position - center
	toward_leader.y = 0
	if toward_leader.length() > 0.5:
		_heading = toward_leader.normalized()
	_anchor = leader.global_position
	_form_up()


## Lines followers up behind you, relative to where you're walking. Looking around
## doesn't move them, so you can stop, turn, and give them orders.
func _form_up() -> void:
	var followers := workers.filter(func(w: Worker) -> bool: return w.order == Worker.Order.FOLLOW)
	if followers.is_empty():
		return
	var right := _heading.cross(Vector3.UP)
	var spots: Array[Vector3] = []
	for i in followers.size():
		@warning_ignore("integer_division")
		var row := i / FOLLOW_COLUMNS
		var in_row := mini(FOLLOW_COLUMNS, followers.size() - row * FOLLOW_COLUMNS)
		var column := i % FOLLOW_COLUMNS - (in_row - 1) / 2.0
		var spot := _anchor - _heading * (FOLLOW_DISTANCE + row * SPACING) + right * column * SPACING
		spots.append(world.walkable_point(spot))
	var assigned := _match_nearest(followers, spots)
	for w: Worker in assigned:
		w.target = assigned[w]


func _ring_of_spots(center: Vector3, count: int, min_radius := 0.0) -> Array[Vector3]:
	if count == 1 and min_radius == 0.0:
		return [world.walkable_point(center)]
	var spots: Array[Vector3] = []
	var radius := maxf(min_radius, SPACING / (2.0 * sin(PI / count)))
	for i in count:
		var angle := TAU * i / count
		spots.append(world.walkable_point(center + Vector3(sin(angle), 0, cos(angle)) * radius))
	return spots


## Gives each spot to the closest unassigned worker, so paths rarely cross.
func _match_nearest(group: Array[Worker], spots: Array[Vector3]) -> Dictionary[Worker, Vector3]:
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
