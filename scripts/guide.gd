class_name Guide
extends Node
## Works out the most useful thing you could do right now. The marker on screen shows it,
## and pointing at the marker counts as pointing at the fire itself, however far it is.

const INTERVAL := 0.25
const CLEAR := 45.0                ## A cold fire this close to raiders can wait.
const SAFE := 90.0
const HOT := Color(1.0, 0.40, 0.32)

@export var squad: Squad
@export var site: Site
@export var raids: Raids
@export var rival: Rival

var text := ""
var keys := ""
var at := Vector3.INF              ## Where the marker goes. INF if the step has no place.
var fire: Outpost                  ## The fire it's about, if any.
var color := Worker.ACCENT
var _clock := 0.0


func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock <= 0.0:
		_clock = INTERVAL
		update()


func update() -> void:
	fire = null
	at = Vector3.INF
	var raider := _raider_at_the_gates()
	var cold := next_cold_fire()
	var target := next_attack()
	if raider:
		_show("Defend", "", raider.global_position + Vector3.UP * 2.6, HOT)
	elif squad.workers.size() < site.room() and site.supplies >= Beacon.SETTLER_COST:
		_show("Add people", "E", Vector3.INF)
	elif target and is_under_attack(target):
		_show("Go with them", "", target.mark_point(), HOT, target)
	elif target and _is_home_safe() and is_strong_enough(target):
		_show("Win: beat out their fire" if target is Stronghold else "Take this fire", "right click", target.mark_point(), HOT, target)
	elif cold and site.supplies >= cold.price():
		_show("Light this fire", "right click", cold.mark_point(), Worker.ACCENT, cold)
	elif cold:
		_show("Next fire: %d of %d supplies" % [site.supplies, cold.price()], "", cold.mark_point(), Color.WHITE, cold)
	else:
		_show("", "", Vector3.INF)
	if fire:
		fire.known = true


## The nearest cold fire that nobody is heading to.
func next_cold_fire() -> Outpost:
	var best: Outpost = null
	for o in site.outposts:
		if not o.is_cold() or not o.crew.is_empty():
			continue
		if best and best.global_position.length() < o.global_position.length():
			continue
		if site.nearest_red_fire(o.global_position, CLEAR) or not _is_quiet(o.global_position):
			continue
		best = o
	return best


## The red camp once you can take it, and until then the red fire nearest your home.
func next_attack() -> Outpost:
	if site.stronghold.red and is_strong_enough(site.stronghold):
		return site.stronghold
	return site.nearest_red_fire(site.beacon.global_position)


## A bad time to send your fighters away is when raiders are close to home.
func _is_home_safe() -> bool:
	if raids.phase == Raids.Phase.GATHERING:
		return false
	return not raids.party().any(func(r: Raider) -> bool: return r.global_position.distance_to(site.beacon.global_position) < SAFE)


func is_strong_enough(target: Outpost) -> bool:
	return squad.fighters().size() >= target.fighters_needed()


func is_under_attack(target: Outpost) -> bool:
	return squad.workers.any(func(w: Worker) -> bool: return w.is_after(target))


func _raider_at_the_gates() -> Raider:
	var best: Raider = null
	var closest := 40.0
	for r: Raider in raids.party():
		if r.beacon and r.global_position.distance_to(r.beacon.global_position) < closest:
			closest = r.global_position.distance_to(r.beacon.global_position)
			best = r
	return best


func _is_quiet(place: Vector3) -> bool:
	if raids.phase == Raids.Phase.GATHERING and raids.camps.any(func(c: Vector3) -> bool: return c.distance_to(place) < CLEAR):
		return false
	return not get_tree().get_nodes_in_group(&"raiders").any(func(r: Raider) -> bool: return r.global_position.distance_to(place) < CLEAR)


func _show(new_text: String, new_keys: String, place: Vector3, new_color := Worker.ACCENT, about: Outpost = null) -> void:
	text = new_text
	keys = new_keys
	at = place
	color = new_color
	fire = about
