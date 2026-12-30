class_name Squad
extends Node3D
## Owns your people: who is selected, what you tell them, and where each one stands.
## Orders go to whoever is selected unless you pass someone else.

signal roster_changed
signal lost(worker: Worker)

const SPACING := 1.7
const MAX_PEOPLE := 80
const SPEAR_DAMAGE := 3
const SHARP_DAMAGE := 4
const RALLY_RADIUS := 12.0     ## People this close to you fight faster.
const TRAIL_STEP := 0.85       ## You leave a crumb this often, and followers line up along them.
const FIRST_ROW := 4           ## Crumbs between you and the first row,
const ROW_CRUMBS := 2          ## and from one row to the next, which makes SPACING.
const TRAIL_LENGTH := 110
const WIDEST := 2.5            ## Places beside the middle of a row, counted in SPACING.
const TURNED_BACK := -0.5
const JUMPED := 5.0            ## Farther than you can walk in a moment: you went to another fire.
const WARMTH := 12.0           ## Wounds heal faster this close to your fire.

@export var leader: Player
@export var world: World
@export var site: Site
@export var worker_scene: PackedScene

var workers: Array[Worker] = []
var _anchor := Vector3.ZERO           ## Where you were when followers last formed up.
var _trail: Array[Crumb] = []         ## Where you've walked, newest last. Empty with no followers.
var _heading := Vector3.FORWARD       ## From your followers to you, when they last gathered.


func _ready() -> void:
	for child in get_children():
		if child is Worker:
			_enlist(child)
			child.face(leader.global_position)
	_anchor = leader.global_position


# --- Who ---

func selection() -> Array[Worker]:
	return workers.filter(func(w) -> bool: return w.selected)


func fighters() -> Array[Worker]:
	return workers.filter(func(w) -> bool: return w.armed)


func settle(point: Vector3, exact := false) -> Worker:
	var worker: Worker = worker_scene.instantiate()
	worker.position = point if exact else world.walkable_point(point)
	add_child(worker)
	_enlist(worker)
	return worker


## Nobody is left. Only for putting a saved game's people in their place.
func empty_out() -> void:
	for w in workers:
		w.hold()  # Whatever they were doing, someone else can do it now.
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
	who.sort_custom(func(a, b) -> bool:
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
	var moved := _flat(leader.global_position - _anchor).length()
	if moved >= TRAIL_STEP:
		_anchor = leader.global_position
		var followers := _followers()
		if followers.is_empty():
			_trail.clear()
		elif _trail.is_empty() or moved > JUMPED:
			_gather_in_front()
		else:
			var speed := Vector2(leader.velocity.x, leader.velocity.z).length()
			for w: Worker in followers:
				w.catch_up = maxf(Worker.CATCH_UP_SPEED, speed * 1.15)
			_drop_crumb()
			_form_up()


## Called while you stand still: followers come to you and stop on the side they came
## from, instead of running around behind you. Walking off lines them up as usual.
func _gather_in_front() -> void:
	_trail.clear()
	_anchor = leader.global_position
	var followers := _followers()
	if followers.is_empty():
		return
	var center := Vector3.ZERO
	for w: Worker in followers:
		center += w.global_position / followers.size()
	var way := NavigationServer3D.map_get_path(get_world_3d().navigation_map, world.on_ground(_anchor), world.on_ground(center), true)
	var last := world.on_ground(_anchor)
	_heading = (last - center) * Vector3(1, 0, 1)
	_heading = _heading.normalized() if _heading.length() > 0.5 else Vector3.FORWARD
	# Back along the way they'll come, then straight on if that's too short for everyone.
	var crumbs: Array[Crumb] = [Crumb.new(last, _heading, world)]
	var room := 0
	var next := 1
	while room < followers.size() and crumbs.size() < TRAIL_LENGTH:
		var left := TRAIL_STEP
		var at := last
		while next < way.size() and _flat(way[next] - at).length() < left:
			left -= _flat(way[next] - at).length()
			at = way[next]
			next += 1
		var ahead := _flat(way[next] - at) if next < way.size() else -crumbs[-1].heading
		at = world.on_ground(at + ahead.normalized() * left)
		if next >= way.size() and not world.is_open(last, at):
			break
		crumbs.append(Crumb.new(at, _flat(last - at).normalized(), world))
		last = at
		if crumbs.size() > FIRST_ROW and (crumbs.size() - 1 - FIRST_ROW) % ROW_CRUMBS == 0:
			room += crumbs[-1].places(_columns(followers.size())).size()
	crumbs.reverse()
	_trail = crumbs
	_form_up()


func _followers() -> Array[Worker]:
	return workers.filter(func(w) -> bool: return w.order == Worker.Order.FOLLOW)


## You walked a little farther. People can always walk where a crumb is, even if you hopped
## up somewhere they can't.
func _drop_crumb() -> void:
	var at := world.walkable_point(leader.global_position)
	var step := _flat(at - _trail[-1].at)
	if step.length() < TRAIL_STEP * 0.4:
		return
	if _trail.size() > 1 and step.normalized().dot(_trail[-1].heading) < TURNED_BACK:
		_trail.clear()  # You turned around. Those ahead of you wait, and join as you pass.
	_trail.append(Crumb.new(at, step.normalized(), world))
	if _trail.size() > TRAIL_LENGTH:
		_trail.pop_front()


## Lines followers up in rows along the way you came. Where it's narrow they walk in a
## thinner, longer line. Looking around doesn't move them, so you can stop, turn, and give
## them orders.
func _form_up() -> void:
	var followers := _followers()
	var columns := _columns(followers.size())
	var spots: Array[Vector3] = []
	var i := _trail.size() - 1 - FIRST_ROW
	while i >= 0 and spots.size() < followers.size():
		var crumb := _trail[i]
		for place in crumb.places(mini(columns, followers.size() - spots.size())):
			spots.append(world.on_ground(place))
		i -= ROW_CRUMBS
	var waiting := followers
	if not spots.is_empty():
		var assigned := match_nearest(followers, spots)
		for w: Worker in assigned:
			w.target = assigned[w]
		waiting = followers.filter(func(w) -> bool: return not assigned.has(w))
	# No room for these yet. They stay where they are, or catch up if you're leaving them behind.
	var tail := _trail[0]
	var line := FIRST_ROW * TRAIL_STEP + float(followers.size()) / columns * SPACING + SPACING * 2.0
	for n in waiting.size():
		var w := waiting[n]
		if _flat(w.target - _anchor).length() > line:
			var turn := Vector3.FORWARD.rotated(Vector3.UP, n * 2.4) * sqrt(n + 1.0) * SPACING * 0.6
			w.target = world.on_ground(tail.at + turn) if world.is_open(tail.at, tail.at + turn) else tail.at


func _columns(count: int) -> int:
	return 3 if count <= 9 else 6


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## One spot in the middle, one ring for a few people, and more rings inside it for a crowd.
func spots_around(center: Vector3, count: int, min_radius := 0.0) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if count == 1 and min_radius == 0.0:
		spots.append(world.walkable_point(center))
		return spots
	var radius := min_radius
	if min_radius == 0.0:
		radius = SPACING / (2.0 * sin(PI / count)) if count <= 6 else SPACING
	var middle := world.walkable_point(center)
	while spots.size() < count:
		var fits := maxi(1, floori(TAU * radius / SPACING + 0.05))
		var here := mini(fits, count - spots.size())
		if min_radius == 0.0 and count <= 6:
			here = count
		for i in here:
			var angle := TAU * i / here
			var at := center + Vector3(sin(angle), 0, cos(angle)) * radius
			# Whatever is in the middle hides the far side, but the last place is right next to it.
			var from := spots[-1] if spots and not world.is_open(middle, at) else middle
			spots.append(world.walkable_near(from, at))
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


## A place you walked past, and how many people fit on each side of it.
class Crumb:
	var at: Vector3
	var heading: Vector3
	var left := 0.0
	var right := 0.0

	func _init(place: Vector3, way: Vector3, world: World) -> void:
		at = place
		heading = way
		right = _room(world, 1.0)
		left = _room(world, -1.0)

	## Places in a row of up to `count` here, from the middle out.
	func places(count: int) -> Array[Vector3]:
		var result: Array[Vector3] = []
		for column in count:
			@warning_ignore("integer_division")
			var side := (column + 1) / 2 * (1 if column % 2 else -1) + (0.0 if count % 2 else -0.5)
			if side >= -left and side <= right:
				result.append(at + heading.cross(Vector3.UP) * side * SPACING)
		return result

	func _room(world: World, side: float) -> float:
		var out := heading.cross(Vector3.UP) * side * SPACING
		if world.is_open(at, at + out * WIDEST):
			return WIDEST
		for wide: float in [1.5, 1.0, 0.5]:
			if world.is_open(at, at + out * wide):
				return wide
		return 0.0
