class_name Rival
extends Node3D
## The other side. It keeps guards at its fires, and every so often sends settlers to
## light the nearest cold fire on its part of the land. Every camp has a patrol out hunting,
## and when you light or take a fire near one of theirs, a party comes to take it back.
## Its raids are in raids.gd.

signal announced(text: String)
signal beaten
signal camp_taken(left: int)

const FIRST_CLAIM := 40.0
const CLAIM_TIME := 38.0
const MAX_OUTPOSTS := 14
const FIRST_OUTPOSTS: Array[int] = [1, 2, 2, 2]  ## Red fires near each camp from the start.
const SETTLERS := 3
const LIGHT_TIME := 8.0
const OUTPOST_GUARDS := 4
const MORE_GUARDS := 3             ## Camps get one more for each raid you beat, up to this many.
const GUARD_TIME := 18.0           ## Between replacements, and only while nobody's fighting there.
const GUARD_RING := 4.6
const GUARDS_PER_RING := 14
const RING_GAP := 1.7
const WAKE_YOU := 170.0            ## Guards farther than this from you,
const WAKE_PEOPLE := 100.0         ## and this from all your people, are only counted.
const CHECK_TIME := 0.5
const STRAY_DISTANCE := 45.0
const QUIET_AFTER_CAMP := 60.0     ## Beating a camp buys you this long without a raid.
const ALARM := 28.0
const ARCHER_GUARDS_FROM := 3      ## From this raid on, small red fires have an archer too.
const PATROLS_FROM := 2            ## The raid after which patrols set out.
const PATROL_SIZE := 3
const PATROL_TIME := 100.0         ## Before a camp sends a new one, once the last is beaten.
const PATROL_PACE := 2.4
const LEG_TIME := 100.0            ## A patrol that hasn't arrived by then goes somewhere else.
const PATROL_BERTH := 75.0         ## They stay this far from your home.
const WAKE_PATROL := 120.0
const RETAKE_FROM := 2             ## The first raid after which they come to take fires back.
const RETAKE_TIME := 35.0          ## After you light or take one,
const RETAKE_REST := 90.0          ## and at least this long after the last time.
const RETAKE_REACH := 260.0        ## How close to one of theirs a fire has to be.
const RETAKERS := 3                ## And one more for every other raid,
const MOST_RETAKERS := 8           ## up to this many.

@export var world: World
@export var site: Site
@export var raids: Raids
@export var you: Player

var enabled := true
var settled_in := false            ## It has lit its first few fires.
var _claim_clock := FIRST_CLAIM
var _check := 0.0
var _watched: Dictionary[Outpost, bool] = {}
var _guard_clocks: Dictionary[Outpost, float] = {}
var _progress: Dictionary[Outpost, float] = {}
var _patrol_clocks: Dictionary[Outpost, float] = {}
var _legs: Dictionary[Outpost, float] = {}
var _wanted: Outpost               ## A fire of yours they're about to come for.
var _wanted_clock := 0.0
var _rest := 0.0


func _ready() -> void:
	for camp in site.camps:
		camp.captured.connect(_on_camp_taken.bind(camp))
	for o in site.outposts:
		o.captured.connect(_on_captured.bind(o))
		o.lit.connect(want_back.bind(o))


## The ones who are really there. See Outpost.asleep.
func guards_of(fire: Outpost) -> Array[Raider]:
	return fire.guards()


func guards_wanted(fire: Outpost) -> int:
	if fire is Stronghold:
		return Settings.scaled(Stronghold.GUARDS[fire.level]) + mini(raids.number - 1, MORE_GUARDS)
	return OUTPOST_GUARDS


func _physics_process(delta: float) -> void:
	if not enabled or not world.is_mapped():
		return
	if not settled_in:
		settled_in = true
		for camp in site.camps:
			for i in FIRST_OUTPOSTS[camp.level]:
				var first := next_claim(camp)
				if first:
					first.turn_red()
	if not raids.waiting:
		_claim_clock -= delta
	if _claim_clock <= 0.0:
		_claim_clock = CLAIM_TIME
		_send_settlers()
	_light_claims(delta)
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_TIME
		_look_around()
		for camp in site.red_camps():
			_lead_patrol(camp)
	_take_back(delta)
	for fire in site.red_fires():
		_post_guards(fire, delta)


## For saved games. Fires go by their place in `fires`.
func remember(fires: Array) -> Dictionary:
	var clocks := {}
	for fire: Outpost in _guard_clocks:
		clocks[fires.find(fire)] = _guard_clocks[fire]
	var patrol_clocks := {}
	for camp: Outpost in _patrol_clocks:
		patrol_clocks[fires.find(camp)] = _patrol_clocks[camp]
	return {settled_in = settled_in, claim_clock = _claim_clock, guard_clocks = clocks,
		patrol_clocks = patrol_clocks, wanted = fires.find(_wanted), wanted_clock = _wanted_clock, rest = _rest}


func recall(data: Dictionary, fires: Array) -> void:
	settled_in = data.settled_in
	_claim_clock = data.claim_clock
	for index: int in data.guard_clocks:
		_guard_clocks[fires[index]] = data.guard_clocks[index]
	var patrol_clocks: Dictionary = data.get("patrol_clocks", {})
	for index: int in patrol_clocks:
		_patrol_clocks[fires[index]] = patrol_clocks[index]
	var wanted: int = data.get("wanted", -1)
	_wanted = fires[wanted] if wanted >= 0 else null
	_wanted_clock = data.get("wanted_clock", 0.0)
	_rest = data.get("rest", 0.0)


# --- Guards ---

## A camp nobody is near only keeps count of its guards. They step out when someone comes.
func _look_around() -> void:
	for fire in site.red_fires():
		_watched[fire] = _is_anyone_near(fire.global_position, WAKE_YOU, WAKE_PEOPLE)
		if _watched[fire]:
			continue
		for guard in guards_of(fire):
			if not guard.foe:
				_send_away(guard)
				fire.asleep += 1
		fire.asleep = mini(fire.asleep, guards_wanted(fire))  # You may have made it easier.
	for r: Raider in raids.party():
		if r.stray and not _is_anyone_near(r.global_position, STRAY_DISTANCE, STRAY_DISTANCE):
			_send_away(r)


func _is_anyone_near(at: Vector3, to_you: float, to_people: float) -> bool:
	return you.global_position.distance_to(at) < to_you \
		or get_tree().get_nodes_in_group(&"workers").any(func(w) -> bool: return w.global_position.distance_to(at) < to_people)


func _send_away(raider: Raider) -> void:
	raider.remove_from_group(&"raiders")
	raider.queue_free()


func _post_guards(fire: Outpost, delta: float) -> void:
	if not _guard_clocks.has(fire):
		_guard_clocks[fire] = GUARD_TIME
		fire.asleep = guards_wanted(fire)
		return
	if fire.asleep > 0 and _watched.get(fire, false):
		fire.asleep -= 1  # One a frame, so a big camp doesn't hold up the game.
		_add_guard(fire)
	_guard_clocks[fire] -= delta
	if _guard_clocks[fire] > 0.0:
		return
	_guard_clocks[fire] = GUARD_TIME
	if fire.guard_count() >= guards_wanted(fire):
		return
	var disturbed := get_tree().get_nodes_in_group(&"workers").any(func(w) -> bool:
		return w.global_position.distance_to(fire.global_position) < ALARM)
	if not disturbed:
		fire.asleep += 1


func _add_guard(fire: Outpost) -> void:
	var place := guards_of(fire).size()
	var angle := place * 2.4  # The golden angle spreads any number evenly.
	@warning_ignore("integer_division")
	var ring := GUARD_RING + RING_GAP * (place / GUARDS_PER_RING)
	var spot := world.walkable_point(fire.global_position + Vector3(sin(angle), 0, cos(angle)) * ring)
	var raider := raids.spawn(spot, false, guard_kind(fire, place))
	raider.guard(fire, spot)
	if fire is Stronghold:
		raider.toughen(Stronghold.GUARD_HEALTH[fire.level])


## Every camp has a chief, some archers, and the later ones brutes.
func guard_kind(fire: Outpost, place: int) -> Raider.Kind:
	if fire is Stronghold:
		if place == 0:
			return Raider.Kind.CHIEF
		if place % 6 == 1 and place / 6.0 < fire.level:
			return Raider.Kind.BRUTE
		return Raider.Kind.ARCHER if place % 5 == 3 else Raider.Kind.BRAWLER
	return Raider.Kind.ARCHER if place == 2 and raids.number >= ARCHER_GUARDS_FROM else Raider.Kind.BRAWLER


# --- Patrols ---

func patrol_of(camp: Outpost) -> Array[Raider]:
	var found: Array[Raider] = []
	for r: Raider in get_tree().get_nodes_in_group(&"raiders"):
		if r.duty == Raider.Duty.PATROL and r.claim == camp:
			found.append(r)
	return found


## Called now and then. Sends a camp's patrol from stop to stop, and a new one out when the
## last was beaten. With nobody around to see them they only move along.
func _lead_patrol(camp: Stronghold) -> void:
	if raids.number < PATROLS_FROM or raids.waiting:
		return
	var patrol := patrol_of(camp)
	if patrol.is_empty():
		_patrol_clocks[camp] = _patrol_clocks.get(camp, 0.0) - CHECK_TIME
		if _patrol_clocks[camp] > 0.0:
			return
		_patrol_clocks[camp] = PATROL_TIME
		for i in PATROL_SIZE:
			var kind := Raider.Kind.ARCHER if i == 0 and raids.number >= Raids.ARCHERS_FROM else Raider.Kind.BRAWLER
			var raider := raids.spawn(camp.global_position + Vector3(6.0 + i * 1.5, 0, 6.0), false, kind)
			raider.toughen(raids.number - 1)
			raider.patrol(camp, raider.global_position)
			patrol.append(raider)
		_legs[camp] = 0.0
	_legs[camp] = _legs.get(camp, 0.0) - CHECK_TIME
	var is_fighting := patrol.any(func(r: Raider) -> bool: return r.foe != null)
	if not is_fighting and (_legs[camp] <= 0.0 or patrol.any(func(r: Raider) -> bool: return r.has_arrived())):
		_legs[camp] = LEG_TIME
		var stop := _next_stop(camp)
		for i in patrol.size():
			patrol[i].post = stop + Vector3(sin(i * TAU / 3.0), 0, cos(i * TAU / 3.0)) * 1.8
	for r in patrol:
		var is_seen := _is_anyone_near(r.global_position, WAKE_PATROL, WAKE_PEOPLE)
		if r.dozing and is_seen:
			r.global_position = world.walkable_point(r.global_position)
		r.doze(not is_seen and not r.foe)
		if r.dozing:
			r.global_position = world.on_ground(r.global_position.move_toward(Vector3(r.post.x, r.global_position.y, r.post.z), PATROL_PACE * CHECK_TIME))


## One of the camp's own fires, or somewhere on the way to yours.
func _next_stop(camp: Stronghold) -> Vector3:
	var own: Array[Outpost] = site.red_fires().filter(func(o: Outpost) -> bool: return _camp_of(o) == camp)
	var from: Vector3 = own.pick_random().global_position
	if randf() < 0.45:
		return world.walkable_point(from + Vector3(5, 0, 5))
	var goal := site.nearest_fire(from).global_position
	var spot := from.lerp(goal, randf_range(0.45, 0.85))
	var home := site.beacon.global_position
	if spot.distance_to(home) < PATROL_BERTH:
		spot = home + (spot - home).normalized() * PATROL_BERTH
	return world.walkable_point(spot)


# --- Taking fires back ---

## You lit or took one. If it's near one of theirs, they'll be back for it.
func want_back(fire: Outpost) -> void:
	if not enabled or _wanted or raids.number < RETAKE_FROM or not site.nearest_red_fire(fire.global_position, RETAKE_REACH):
		return
	_wanted = fire
	_wanted_clock = RETAKE_TIME


## They come between raids, so there's less time to rest.
func _take_back(delta: float) -> void:
	_rest -= delta
	if not _wanted:
		return
	_wanted_clock -= delta
	if not _wanted.is_lit():
		_wanted = null
		return
	if _wanted_clock > 0.0 or _rest > 0.0 or raids.phase != Raids.Phase.CALM or raids.waiting:
		return
	var from := site.nearest_red_fire(_wanted.global_position)
	if from:
		_rest = RETAKE_REST
		for i in retakers():
			var kind := Raider.Kind.BRAWLER
			if i == 0 and raids.number >= Raids.BRUTES_FROM:
				kind = Raider.Kind.BRUTE
			elif i % 3 == 1 and raids.number >= Raids.ARCHERS_FROM:
				kind = Raider.Kind.ARCHER
			var raider := raids.spawn(from.global_position + Vector3(4.0 + 1.5 * (i % 3), 0, 1.6 * floorf(i / 3.0)), false, kind)
			raider.toughen(raids.number - 1)
			raider.retake(_wanted)
		Sounds.play("horn", from.global_position + Vector3.UP * 3.0, 2.0, 60.0)
		announced.emit("Red wants a fire back")
	_wanted = null


func retakers() -> int:
	@warning_ignore("integer_division")
	return mini(Settings.scaled(RETAKERS + raids.number / 2), MOST_RETAKERS)


# --- Spreading ---

## The nearest cold fire to any red one, as long as it's closer to a red camp than to you.
## With `near`, the nearest one to that camp.
func next_claim(near: Stronghold = null) -> Outpost:
	var best: Outpost = null
	var best_distance := INF
	for o in site.outposts:
		if not o.is_cold() or not o.crew.is_empty():
			continue
		var camp := near if near else site.nearest_camp(o.global_position)
		if not camp or camp.global_position.distance_to(o.global_position) > o.global_position.distance_to(site.beacon.global_position):
			continue
		var from: Outpost = near if near else site.nearest_red_fire(o.global_position)
		var distance := from.global_position.distance_to(o.global_position)
		if distance < best_distance:
			best = o
			best_distance = distance
	return best


func _send_settlers() -> void:
	var goal := next_claim()
	if not goal or site.red_fires().size() - site.red_camps().size() >= MAX_OUTPOSTS or not _settlers().is_empty():
		return
	var from := site.nearest_red_fire(goal.global_position)
	for i in SETTLERS:
		raids.spawn(from.global_position + Vector3(3.2, 0, i * 1.6)).settle(goal)


func _settlers() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"raiders").filter(func(r) -> bool: return r.duty == Raider.Duty.SETTLE)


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


## A camp's fires go out with it, and it takes the rest a while to raid you again.
func _on_camp_taken(camp: Stronghold) -> void:
	for r: Raider in guards_of(camp):
		r.abandon()
	_guard_clocks.erase(camp)
	for r in patrol_of(camp):
		r.doze(false)
		r.abandon()
	_wanted = null
	_rest = QUIET_AFTER_CAMP
	for o in site.outposts:
		if o.red and _camp_of(o) == camp:
			for r: Raider in guards_of(o):
				r.abandon()
			_guard_clocks.erase(o)
			o.go_out()
	raids.hold_off(QUIET_AFTER_CAMP)
	var left := site.red_camps().size()
	camp_taken.emit(left)
	if left == 0:
		beaten.emit()


## Whose a red fire is: the camp closest to it, beaten or not.
func _camp_of(fire: Outpost) -> Stronghold:
	var best: Stronghold = null
	for camp in site.camps:
		if not best or camp.global_position.distance_to(fire.global_position) < best.global_position.distance_to(fire.global_position):
			best = camp
	return best


## Guards left behind turn on the fire you just took.
func _on_captured(fire: Outpost) -> void:
	for r: Raider in guards_of(fire):
		r.abandon()
	_guard_clocks.erase(fire)
	want_back(fire)
	announced.emit("Fire taken!")
	Sounds.play("good")
