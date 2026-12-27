class_name Rival
extends Node3D
## The other side. It keeps guards at its fires, and every so often sends settlers to
## light the nearest cold fire on its half of the land. Its raids are in raids.gd.

signal announced(text: String)
signal beaten

const FIRST_CLAIM := 40.0
const CLAIM_TIME := 45.0
const MAX_OUTPOSTS := 4
const SETTLERS := 2
const LIGHT_TIME := 8.0
const OUTPOST_GUARDS := 3
const CAMP_GUARDS := 8             ## At first. One more for every raid you've beaten.
const MAX_CAMP_GUARDS := 11
const CAMP_GUARD_HEALTH := 6       ## On top of what others have.
const GUARD_TIME := 18.0           ## Between replacements, and only while nobody's fighting there.
const GUARD_RING := 4.6
const ALARM := 28.0

@export var world: World
@export var site: Site
@export var raids: Raids

var enabled := true
var _claim_clock := FIRST_CLAIM
var _guard_clocks: Dictionary[Outpost, float] = {}
var _progress: Dictionary[Outpost, float] = {}


func _ready() -> void:
	site.stronghold.captured.connect(beaten.emit)
	for o in site.outposts:
		o.captured.connect(_on_captured.bind(o))


func guards_of(fire: Outpost) -> Array[Raider]:
	return fire.guards()


func guards_wanted(fire: Outpost) -> int:
	if fire is Stronghold:
		return mini(MAX_CAMP_GUARDS, CAMP_GUARDS + raids.number - 1)
	return OUTPOST_GUARDS


func _physics_process(delta: float) -> void:
	if not enabled or not world.is_mapped():
		return
	_claim_clock -= delta
	if _claim_clock <= 0.0:
		_claim_clock = CLAIM_TIME
		_send_settlers()
	_light_claims(delta)
	for fire in site.red_fires():
		_post_guards(fire, delta)


# --- Guards ---

func _post_guards(fire: Outpost, delta: float) -> void:
	if not _guard_clocks.has(fire):
		_guard_clocks[fire] = GUARD_TIME
		while guards_of(fire).size() < guards_wanted(fire):
			_add_guard(fire)
		return
	_guard_clocks[fire] -= delta
	if _guard_clocks[fire] > 0.0:
		return
	_guard_clocks[fire] = GUARD_TIME
	var disturbed := get_tree().get_nodes_in_group(&"workers").any(func(w: Worker) -> bool:
		return w.global_position.distance_to(fire.global_position) < ALARM)
	if not disturbed and guards_of(fire).size() < guards_wanted(fire):
		_add_guard(fire)


func _add_guard(fire: Outpost) -> void:
	var angle := guards_of(fire).size() * 2.4  # The golden angle spreads any number evenly.
	var spot := world.walkable_point(fire.global_position + Vector3(sin(angle), 0, cos(angle)) * GUARD_RING)
	var raider := raids.spawn(spot)
	raider.guard(fire, spot)
	if fire is Stronghold:
		raider.toughen(CAMP_GUARD_HEALTH)


# --- Spreading ---

## The nearest cold fire to any red one, as long as it's closer to the red camp than to you.
func next_claim() -> Outpost:
	var best: Outpost = null
	var best_distance := INF
	for o in site.outposts:
		if not o.is_cold() or not o.crew.is_empty():
			continue
		var from_camp := o.global_position.distance_to(site.stronghold.global_position)
		if from_camp > o.global_position.distance_to(site.beacon.global_position):
			continue
		var from := site.nearest_red_fire(o.global_position)
		var distance := from.global_position.distance_to(o.global_position)
		if distance < best_distance:
			best = o
			best_distance = distance
	return best


func _send_settlers() -> void:
	var goal := next_claim()
	if not goal or site.red_fires().size() - 1 >= MAX_OUTPOSTS or not _settlers().is_empty():
		return
	var from := site.nearest_red_fire(goal.global_position)
	for i in SETTLERS:
		raids.spawn(from.global_position + Vector3(3.2, 0, i * 1.6)).settle(goal)


func _settlers() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"raiders").filter(func(r: Raider) -> bool: return r.duty == Raider.Duty.SETTLE)


func _light_claims(delta: float) -> void:
	for r: Raider in _settlers():
		if not r.claim.is_cold():
			# Someone got there first. Yours gets raided, theirs gets another guard.
			if r.claim.red:
				r.guard(r.claim, r.global_position)
			else:
				r.raid()
		elif r.is_settling():
			_progress[r.claim] = _progress.get(r.claim, 0.0) + delta / LIGHT_TIME / SETTLERS
			if _progress[r.claim] >= 1.0:
				_progress.erase(r.claim)
				_guard_clocks[r.claim] = GUARD_TIME
				r.claim.turn_red()
				announced.emit("Red took a fire")


## Guards left behind turn on the fire you just took.
func _on_captured(fire: Outpost) -> void:
	for r: Raider in guards_of(fire):
		r.raid()
	_guard_clocks.erase(fire)
	announced.emit("Fire taken!")
	Sounds.play("good")
