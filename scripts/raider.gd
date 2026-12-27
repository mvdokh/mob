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
const ALARM_AGGRO_RADIUS := 22.0   ## Hit one guard, or their fire, and they all come.
const LEASH := 22.0                ## Guards don't chase anyone farther from their post than this.
const MARSH_AGGRO_RADIUS := 2.5
const PLAYER_AGGRO_RADIUS := 3.5   ## Shorter, so you can't lead a whole raid away.
const SETTLE_REACH := 4.0
const COLOR := Color(0.62, 0.16, 0.14)

var duty := Duty.RAID
var beacon: Beacon                 ## The fire it's going for.
var claim: Outpost                 ## The cold fire a settler is after, or the red one a guard keeps.
var post := Vector3.ZERO           ## Where a guard stands.
var site: Site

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


func is_settling() -> bool:
	return duty == Duty.SETTLE and not foe and _flat(claim.global_position - global_position).length() < SETTLE_REACH


func take_damage(amount: int) -> void:
	if duty == Duty.GUARD:
		claim.alarm = Outpost.ALARM_TIME
	super(amount)


func _choose_foe() -> void:
	var radius := AGGRO_RADIUS
	if duty == Duty.GUARD:
		radius = ALARM_AGGRO_RADIUS if claim.alarm > 0.0 else GUARD_AGGRO_RADIUS
	foe = closest_in(&"reachable", global_position, radius)
	if foe and _world.biome_at(foe.global_position) == WorldPlan.Biome.MARSH \
			and _flat(foe.global_position - global_position).length() > MARSH_AGGRO_RADIUS:
		foe = null
	var to_you := _flat(_you.global_position - global_position).length()
	if not _you.down and to_you < (radius if duty == Duty.GUARD else PLAYER_AGGRO_RADIUS) \
			and (not foe or to_you < _flat(foe.global_position - global_position).length()):
		foe = _you
	if duty == Duty.GUARD:
		if foe and _flat(foe.global_position - post).length() > LEASH:
			foe = null
	elif not foe and duty == Duty.RAID:
		if not beacon or not beacon.is_lit():
			beacon = site.nearest_fire(global_position)
		foe = beacon


func _wanted_velocity(delta: float) -> Vector3:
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
	if to.length() <= (Beacon.HIT_REACH if foe is Beacon else REACH):
		_planted = true
		_strike(foe)
		return Vector3.ZERO
	if _just_got_stuck(delta):
		_squeeze_time = SQUEEZE_TIME
	return _steer(foe.global_position, SPEED, 0.5)


func _update_pose() -> void:
	if foe and _flat(foe.global_position - global_position).length() < 6.0:
		_body.act = Puppet.Act.READY
	else:
		_body.act = Puppet.Act.HAMMER if is_settling() else Puppet.Act.NONE
