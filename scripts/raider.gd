class_name Raider
extends Unit
## One of the rival's people. Raiders walk to the nearest of your fires and beat it out,
## then the next, until your beacon is gone. Guards stay by a red fire. Settlers walk to a
## cold fire, light it red, and stay to guard it. All of them turn on anyone who gets
## close, you included, but have trouble spotting people in a marsh.

enum Duty { RAID, GUARD, SETTLE }

const SPEED := 3.3
const AGGRO_RADIUS := 5.5
const GUARD_AGGRO_RADIUS := 10.0
const ALARM_AGGRO_RADIUS := 34.0   ## Hit one guard, or their fire, and they all come.
const LEASH := 22.0                ## Guards don't chase anyone farther from their post than this,
const ALARM_LEASH := 36.0          ## or this, once someone attacks. Rifles can't just pick them off.
const MARSH_AGGRO_RADIUS := 2.5
const PLAYER_AGGRO_RADIUS := 3.5   ## Shorter, so you can't lead a whole raid away.
const SETTLE_REACH := 4.0
const ANGER_TIME := 9.0            ## How long someone you shot keeps coming after you.
const COLOR := Color(0.62, 0.16, 0.14)
## Up on a roof or in the air you're out of reach, so they throw stones.
const THROW_RANGE := 26.0
const THROW_WAIT := 2.8
const STONE_SPEED := 19.0
const STONE_REACH := 1.3           ## It misses if you've moved farther than this by the time it lands.

var duty := Duty.RAID
var beacon: Beacon                 ## The fire it's going for.
var claim: Outpost                 ## The cold fire a settler is after, or the red one a guard keeps.
var post := Vector3.ZERO           ## Where a guard stands.
var site: Site
var stray := false                 ## Its camp is gone. Out of everyone's sight, it runs off.
var _angry := 0.0
var _throw_wait := randf() * THROW_WAIT
var _watches := randf() < 0.5      ## Looks out over the land while on guard.

@onready var _you: Player = get_tree().get_first_node_in_group(&"player")


func _ready() -> void:
	max_health = 8
	health = max_health
	damage = 2
	attack_interval = 1.3
	super()
	add_to_group(&"raiders")
	_material.albedo_color = COLOR.lightened(randf() * 0.12)
	_material.emission = Color(1, 0.9, 0.8)
	_body.tool = Puppet.Tool.CLUB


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


## Its fire was taken. It fights on, but not for long.
func abandon() -> void:
	raid()
	stray = true


func is_settling() -> bool:
	return duty == Duty.SETTLE and not foe and _flat(claim.global_position - global_position).length() < SETTLE_REACH


## Shot from afar: this one, and everyone close enough to see it, comes for you.
func provoke() -> void:
	for other: Raider in get_tree().get_nodes_in_group(&"raiders"):
		if other == self or _flat(other.global_position - global_position).length() < 7.0:
			other._angry = ANGER_TIME


func take_damage(amount: int) -> void:
	if duty == Duty.GUARD:
		claim.alarm = Outpost.ALARM_TIME
	super(amount)


func _choose_foe() -> void:
	var radius := AGGRO_RADIUS
	if duty == Duty.GUARD:
		radius = ALARM_AGGRO_RADIUS if claim.alarm > 0.0 else GUARD_AGGRO_RADIUS
	foe = closest_in(&"reachable", global_position, radius)
	var is_alert := duty == Duty.GUARD and claim.alarm > 0.0  # Then hiding in a marsh is no use.
	if foe and not is_alert and _world.biome_at(foe.global_position) == WorldPlan.Biome.MARSH \
			and _flat(foe.global_position - global_position).length() > MARSH_AGGRO_RADIUS:
		foe = null
	var to_you := _flat(_you.global_position - global_position).length()
	if not _you.down and to_you < (radius if duty == Duty.GUARD else PLAYER_AGGRO_RADIUS) \
			and (not foe or to_you < _flat(foe.global_position - global_position).length()):
		foe = _you
	if _angry > 0.0 and not _you.down and not (foe is Worker and _flat(foe.global_position - global_position).length() < AGGRO_RADIUS):
		foe = _you
		return
	if duty == Duty.GUARD:
		if foe and _flat(foe.global_position - post).length() > (ALARM_LEASH if is_alert else LEASH):
			foe = null
	elif not foe and duty == Duty.RAID:
		if not beacon or not beacon.is_lit():
			beacon = site.nearest_fire(global_position)
		foe = beacon


func _wanted_velocity(delta: float) -> Vector3:
	_angry -= delta
	_planted = false
	if not foe:
		var goal := post if duty == Duty.GUARD else claim.global_position
		var reach := 0.8 if duty == Duty.GUARD else SETTLE_REACH - 0.6
		if _flat(goal - global_position).length() < reach:
			_planted = true
			return Vector3.ZERO
		if _just_got_stuck(delta):
			_squeeze_time = SQUEEZE_TIME
		return _steer(goal, SPEED, 0.5)
	var to := _flat(foe.global_position - global_position)
	if foe == _you and _you.is_aloft():
		if to.length() < THROW_RANGE and _can_see_you():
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
	return _steer(foe.global_position, SPEED, 0.5)


func _can_see_you() -> bool:
	var query := PhysicsRayQueryParameters3D.create(aim_center() + Vector3.UP * 0.7, _you.global_position + Vector3.UP * 1.4, World.LAYER | World.PROP_LAYER | Station.SOLID_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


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
	if foe and _flat(foe.global_position - global_position).length() < 6.0:
		_body.act = Puppet.Act.READY
	else:
		_body.act = Puppet.Act.KNEEL if is_settling() else Puppet.Act.WATCH if duty == Duty.GUARD and _watches else Puppet.Act.NONE
