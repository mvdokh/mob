class_name Raider
extends Unit
## One of the rival's people. What they do depends on their duty:
## - Raiders go for the nearest of your fires and beat it out, then the next.
## - Guards stay by a red fire. Settlers light a cold one red and stay to guard it.
## - Patrols walk the land between their fires and hunt whoever they meet.
## - Avengers march on one fire of yours, beat it out and light it red again.
## All of them turn on anyone who gets close, you included, but have trouble spotting people
## in a marsh. How they fight depends on their kind, see KINDS.

signal announced(text: String)

enum Duty { RAID, GUARD, SETTLE, PATROL, RETAKE }
enum Kind { BRAWLER, ARCHER, THIEF, BRUTE, CHIEF }

const KINDS := {
	Kind.BRAWLER: {health = 8, damage = 2, wait = 1.3, speed = 3.3, tool = Puppet.Tool.CLUB, size = Vector3.ONE, color = Color(0.50, 0.11, 0.10)},
	Kind.ARCHER: {health = 6, damage = 2, wait = 2.4, speed = 3.4, tool = Puppet.Tool.BOW, size = Vector3.ONE, color = Color(0.40, 0.13, 0.09)},
	Kind.THIEF: {health = 7, damage = 1, wait = 1.2, speed = 4.7, tool = Puppet.Tool.SWORD, size = Vector3(0.95, 0.96, 0.95), color = Color(0.20, 0.08, 0.09)},
	Kind.BRUTE: {health = 30, damage = 4, wait = 2.0, speed = 2.7, tool = Puppet.Tool.MAUL, size = Vector3(1.26, 1.20, 1.26), color = Color(0.36, 0.09, 0.09)},
	Kind.CHIEF: {health = 32, damage = 4, wait = 1.3, speed = 3.5, tool = Puppet.Tool.AXE, size = Vector3(1.10, 1.09, 1.10), color = Color(0.52, 0.09, 0.08)},
}
const AGGRO_RADIUS := 7.5
const GUARD_AGGRO_RADIUS := 10.0
const PATROL_AGGRO_RADIUS := 15.0
const ALARM_AGGRO_RADIUS := 34.0   ## Hit one guard, or their fire, and they all come.
const LEASH := 22.0                ## Guards don't chase anyone farther from their post than this,
const ALARM_LEASH := 36.0          ## or this, once someone attacks. Rifles can't just pick them off.
const MARSH_AGGRO_RADIUS := 2.5
const PLAYER_AGGRO_RADIUS := 4.0   ## Shorter, so you can't lead a whole raid away.
const SETTLE_REACH := 4.0
const ANGER_TIME := 9.0            ## How long someone you shot keeps coming after you.
const COLOR := Color(0.50, 0.11, 0.10)
## Up on a roof or in the air you're out of reach, so they throw stones.
const THROW_RANGE := 26.0
const THROW_WAIT := 2.8
const STONE_SPEED := 19.0
const STONE_REACH := 1.3           ## It misses if you've moved farther than this by the time it lands.
const ARROW_RANGE := 17.0
const ARROW_SPEED := 30.0
const TOO_CLOSE := 6.0             ## Archers back away from anyone nearer than this.
const FIRE_ARROW := 1              ## What an arrow does to a fire.
const SWEEP := 2.7                 ## A brute hits everyone in front of it this close.
const LEAD_REACH := 9.0            ## Near a chief, the others hit faster.
const LED_HASTE := 0.85
const STEAL_REACH := 3.7
const STEAL_TIME := 2.2
const HAUL := 10                   ## What a thief takes, and more in later raids.
const PATIENCE := 4.0              ## Someone it can't get to for this long,
const FORGET := 15                 ## it leaves alone for this many seconds.
const RUN_TIME := 50.0             ## If you haven't caught it by then, it got away.

var kind := Kind.BRAWLER           ## Set it before adding the raider.
var duty := Duty.RAID
var beacon: Beacon                 ## The fire it's going for.
var claim: Outpost                 ## The cold fire a settler is after, the red one a guard keeps, a patrol's camp, or the one to take back.
var post := Vector3.ZERO           ## Where a guard stands, or where a patrol is headed.
var den := Vector3.INF             ## Where a thief runs to.
var haul := HAUL
var stolen := 0                    ## Supplies of yours it's carrying.
var site: Site
var stray := false                 ## Its camp is gone. Out of everyone's sight, it runs off.
var dozing := false                ## Nobody's near, so it's only moved along now and then.
var _speed := 3.3
var _angry := 0.0
var _led := 0.0
var _lead_wait := 0.0
var _busy := 0.0
var _running := 0.0
var _throw_wait := randf() * THROW_WAIT
var _next_look := 0
var _chase_time := 0.0
var _given_up: Dictionary[int, int] = {}  ## Who it can't get to, and until which frame.
var _sees := false
var _watches := randf() < 0.5      ## Looks out over the land while on guard.

@onready var _you: Player = get_tree().get_first_node_in_group(&"player")


func _enter_tree() -> void:
	($Body as Puppet).kind = kind


func _ready() -> void:
	var traits: Dictionary = KINDS[kind]
	max_health = traits.health
	health = max_health
	damage = traits.damage
	attack_interval = traits.wait
	_speed = traits.speed
	super()
	add_to_group(&"raiders")
	_material.albedo_color = (traits.color as Color).lightened(randf() * 0.10)
	_material.emission = Color(1, 0.9, 0.8)
	_body.scale = traits.size
	_body.tool = traits.tool


func toughen(extra_health: int) -> void:
	max_health += extra_health
	health = max_health


func guard(fire: Outpost, at: Vector3) -> void:
	duty = Duty.GUARD
	claim = fire
	post = at


func settle(fire: Outpost) -> void:
	duty = Duty.SETTLE
	claim = fire


func raid() -> void:
	duty = Duty.RAID


func patrol(camp: Outpost, to: Vector3) -> void:
	duty = Duty.PATROL
	claim = camp
	post = to


func retake(fire: Outpost) -> void:
	duty = Duty.RETAKE
	claim = fire
	beacon = fire


## Its fire was taken. It fights on, but not for long.
func abandon() -> void:
	raid()
	stray = true


## On its way to one of your fires.
func is_attacking() -> bool:
	return duty == Duty.RAID or duty == Duty.RETAKE


func is_settling() -> bool:
	return duty == Duty.SETTLE and not foe and _flat(claim.global_position - global_position).length() < SETTLE_REACH


func has_arrived() -> bool:
	return not foe and _flat(post - global_position).length() < 3.0


## Too far from anyone to be worth moving step by step.
func doze(on: bool) -> void:
	if dozing == on:
		return
	dozing = on
	visible = not on
	_has_path = false
	velocity = Vector3.ZERO
	_agent.avoidance_enabled = not on
	set_physics_process(not on)


## Shot from afar: this one, and everyone close enough to see it, comes for you.
func provoke() -> void:
	for other: Raider in get_tree().get_nodes_in_group(&"raiders"):
		if other == self or _flat(other.global_position - global_position).length() < 7.0:
			other._angry = ANGER_TIME


func take_damage(amount: int) -> void:
	if duty == Duty.GUARD:
		claim.alarm = Outpost.ALARM_TIME
	super(amount)


## What a thief took goes back to you.
func _die() -> void:
	if stolen > 0:
		site.earn(stolen)
		Shapes.popup(get_parent(), "+%d" % stolen, global_position + Vector3.UP * 2.0, Worker.ACCENT)
		announced.emit("You got it back")
		stolen = 0
		_body.loot = false
	super()


func _haste() -> float:
	return LED_HASTE if _led > 0.0 else 1.0


## Everyone around a chief fights harder.
func _lead() -> void:
	_lead_wait -= THINK_INTERVAL
	if _lead_wait > 0.0:
		return
	_lead_wait = 1.0
	for other: Raider in get_tree().get_nodes_in_group(&"raiders"):
		if other != self and _flat(other.global_position - global_position).length() < LEAD_REACH:
			other._led = 1.6


func _choose_foe() -> void:
	if kind == Kind.CHIEF:
		_lead()
	if _is_stealing():
		foe = null
		return
	if duty == Duty.RETAKE and not claim.is_lit():
		_finish_retaking()
	var is_alert := duty == Duty.GUARD and claim.alarm > 0.0  # Then hiding in a marsh is no use.
	var radius := AGGRO_RADIUS
	match duty:
		Duty.GUARD:
			radius = ALARM_AGGRO_RADIUS if is_alert else GUARD_AGGRO_RADIUS
		Duty.PATROL:
			radius = PATROL_AGGRO_RADIUS
	if kind == Kind.ARCHER:
		radius = maxf(radius, ARROW_RANGE)
	foe = closest_in(&"reachable", global_position, radius)
	if foe and not is_alert and _world.biome_at(foe.global_position) == WorldPlan.Biome.MARSH \
			and _flat(foe.global_position - global_position).length() > MARSH_AGGRO_RADIUS:
		foe = null
	var to_you := _flat(_you.global_position - global_position).length()
	if not _you.down and _can_get(_you) and to_you < (PLAYER_AGGRO_RADIUS if is_attacking() and kind != Kind.ARCHER else radius) \
			and (not foe or to_you < _flat(foe.global_position - global_position).length()):
		foe = _you
	if _angry > 0.0 and not _you.down and _can_get(_you) and not (foe is Worker and _flat(foe.global_position - global_position).length() < AGGRO_RADIUS):
		foe = _you
		return
	if duty == Duty.GUARD:
		if foe and _flat(foe.global_position - post).length() > (ALARM_LEASH if is_alert else LEASH):
			foe = null
	elif not foe and duty == Duty.RAID:
		if not beacon or not beacon.is_lit():
			beacon = site.nearest_fire(global_position)
		foe = beacon
	elif not foe and duty == Duty.RETAKE:
		foe = claim


## The fire it came for is out, so light it red. A camp of yours stays dark, and it goes on
## to the next fire.
func _finish_retaking() -> void:
	if claim.red:
		guard(claim, global_position)
	elif claim is Stronghold:
		raid()
	else:
		settle(claim)


func _wanted_velocity(delta: float) -> Vector3:
	_angry -= delta
	_led -= delta
	_planted = false
	if _is_stealing():
		return _steal(delta)
	if not foe:
		var goal := claim.global_position if duty == Duty.SETTLE else post
		var reach := SETTLE_REACH - 0.6 if duty == Duty.SETTLE else 0.8 if duty == Duty.GUARD else 1.6
		if _flat(goal - global_position).length() < reach:
			_planted = true
			return Vector3.ZERO
		if _just_got_stuck(delta):
			_squeeze_time = SQUEEZE_TIME
		return _steer(goal, _speed * (0.72 if duty == Duty.PATROL else 1.0), 0.5)
	var to := _flat(foe.global_position - global_position)
	if kind == Kind.ARCHER and to.length() < ARROW_RANGE * (0.6 if foe is Beacon else 0.95) and _can_see(foe):
		return _shoot_at(foe, to)
	if foe == _you and _you.is_aloft():
		if to.length() < THROW_RANGE and _can_see(_you):
			_planted = true
			face(_you.global_position)
			_throw_wait -= delta
			if _throw_wait <= 0.0:
				_throw_wait = THROW_WAIT * randf_range(0.8, 1.3)
				_throw_stone()
			return Vector3.ZERO
		if to.length() < REACH:
			_planted = true
			return Vector3.ZERO
	elif to.length() <= (Beacon.HIT_REACH if foe is Beacon else REACH):
		_planted = true
		_strike(foe)
		return Vector3.ZERO
	if _just_got_stuck(delta):
		_squeeze_time = SQUEEZE_TIME
	_chase_time = _chase_time + delta if _flat(velocity).length() < 0.6 and not foe is Beacon else 0.0
	if _chase_time > PATIENCE:
		_chase_time = 0.0
		_given_up[foe.get_instance_id()] = Engine.get_physics_frames() + FORGET * Engine.physics_ticks_per_second
	return _steer(foe.global_position, _speed, 0.5)


func _can_choose(other: Unit) -> bool:
	return _can_get(other)


## Not up on a cliff or shut in somewhere, as far as it knows.
func _can_get(who: Node3D) -> bool:
	return _given_up.is_empty() or _given_up.get(who.get_instance_id(), 0) < Engine.get_physics_frames()


## A brute's hammer catches everyone in front of it.
func _strike(target: Node3D) -> void:
	var lands := _cooldown <= 0.0
	super(target)
	if not lands or kind != Kind.BRUTE:
		return
	var way := _flat(target.global_position - global_position).normalized()
	@warning_ignore("integer_division")
	var harm := damage / 2
	for other: Unit in get_tree().get_nodes_in_group(&"reachable"):
		if other != target and _is_in_sweep(other.global_position, way):
			other.take_damage(harm)
	if target != _you and not _you.down and not _you.is_aloft() and _is_in_sweep(_you.global_position, way):
		_you.take_damage(harm)


func _is_in_sweep(at: Vector3, way: Vector3) -> bool:
	var to := _flat(at - global_position)
	return to.length() < SWEEP and to.normalized().dot(way) > 0.2


# --- Archers ---

## An arrow whenever one is ready, and in between, keep away from anyone too close.
func _shoot_at(target: Node3D, to: Vector3) -> Vector3:
	face(target.global_position)
	if _cooldown <= 0.0:
		_cooldown = attack_interval * _haste() * randf_range(0.9, 1.15)
		_body.strike()
		var from := aim_center() + Vector3.UP * 0.4
		var at := target.global_position + Vector3.UP * (1.6 if target is Beacon else 1.0)
		Sounds.play("bow", from, -6.0, 8.0)
		Shots.arrow(get_parent(), from, at, ARROW_SPEED)
		var flight := get_parent().create_tween()
		flight.tween_interval(from.distance_to(at) / ARROW_SPEED)
		flight.tween_callback(_arrow_lands.bind(target.get_instance_id(), target.global_position, FIRE_ARROW if target is Beacon else damage))
	if to.length() < TOO_CLOSE and not target is Beacon and _cooldown < attack_interval * 0.8:
		var back := _world.walkable_near(global_position, global_position - to.normalized() * 5.0)
		if _flat(back - global_position).length() > 1.5:
			return _steer(back, _speed, 2.0)
	_planted = true
	return Vector3.ZERO


## You can step out of its way. Everyone else is hit.
static func _arrow_lands(id: int, at: Vector3, harm: int) -> void:
	var target := instance_from_id(id) as Node3D
	if not target or not target.is_inside_tree():
		return
	if target is Player and (target.down or target.global_position.distance_to(at) > STONE_REACH * 0.8):
		return
	target.take_damage(harm)


# --- Thieves ---

func _is_stealing() -> bool:
	return kind == Kind.THIEF and duty == Duty.RAID and den != Vector3.INF and (stolen > 0 or site.supplies > 0)


## Slip past everyone, fill a sack at one of your fires, and run.
func _steal(delta: float) -> Vector3:
	if stolen == 0:
		if not beacon or not beacon.is_lit():
			beacon = site.nearest_fire(global_position)
		if _flat(beacon.global_position - global_position).length() < STEAL_REACH:
			_planted = true
			face(beacon.global_position)
			_busy += delta
			if _busy >= STEAL_TIME:
				stolen = mini(haul, site.supplies)
				site.supplies -= stolen
				_body.loot = true
				beacon = null
				Shapes.popup(get_parent(), "-%d" % stolen, global_position + Vector3.UP * 2.0, Guide.HOT)
				announced.emit("Stop the thief!")
			return Vector3.ZERO
	else:
		_running += delta
		if _flat(den - global_position).length() < 5.0 or _running > RUN_TIME:
			_get_away()
			return Vector3.ZERO
	if _just_got_stuck(delta):
		_squeeze_time = SQUEEZE_TIME
	return _steer(den if stolen > 0 else beacon.global_position, _speed * (0.88 if stolen > 0 else 1.0), 0.5)


func _get_away() -> void:
	announced.emit("The thief got away")
	remove_from_group(&"raiders")
	set_physics_process(false)
	queue_free()


## Nothing in the way. A fire is solid itself, so that one's always in sight.
func _can_see(target: Node3D) -> bool:
	if target is Beacon:
		return true
	if Engine.get_physics_frames() >= _next_look:
		_next_look = Engine.get_physics_frames() + 12 + randi() % 6
		var query := PhysicsRayQueryParameters3D.create(aim_center() + Vector3.UP * 0.7, target.global_position + Vector3.UP * 1.4, World.LAYER | World.PROP_LAYER | Station.SOLID_LAYER)
		_sees = get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	return _sees


func _throw_stone() -> void:
	_body.strike()
	var from := aim_center() + Vector3.UP * 0.8
	var at := _you.global_position + Vector3.UP
	var seconds := from.distance_to(at) / STONE_SPEED
	Sounds.play("swing", from, -8.0, 4.0)
	Shots.stone(get_parent(), from, at, seconds)
	await get_tree().create_timer(seconds, false).timeout
	if _you.global_position.distance_to(at - Vector3.UP) < STONE_REACH:
		_you.take_damage(1)


func _update_pose() -> void:
	if _busy > 0.0 and stolen == 0 and _is_stealing():
		_body.act = Puppet.Act.SEARCH
	elif foe and kind == Kind.ARCHER and _planted:
		_body.act = Puppet.Act.AIM
	elif foe and _flat(foe.global_position - global_position).length() < 6.0:
		_body.act = Puppet.Act.READY
	elif is_settling():
		_body.act = Puppet.Act.KNEEL
	else:
		_body.act = Puppet.Act.WATCH if _watches and duty in [Duty.GUARD, Duty.PATROL] else Puppet.Act.NONE
