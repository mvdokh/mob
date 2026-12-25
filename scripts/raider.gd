class_name Raider
extends Unit
## Walks to the nearest lit fire and beats it out, then the next, until your beacon is gone.
## Turns on anyone who gets close on the way, you included, but has trouble spotting
## people in a marsh.

const SPEED := 3.3
const AGGRO_RADIUS := 5.5
const MARSH_AGGRO_RADIUS := 2.5
const PLAYER_AGGRO_RADIUS := 3.5   ## Shorter, so you can't lead a whole raid away.
const BEACON_REACH := 3.4
const COLOR := Color(0.62, 0.16, 0.14)

var beacon: Beacon                 ## The fire it's going for.
var site: Site

@onready var _you: Player = get_tree().get_first_node_in_group(&"player")


func _ready() -> void:
	max_health = 8
	health = max_health
	damage = 2
	attack_interval = 1.3
	super()
	add_to_group(&"raiders")
	_material.albedo_color = COLOR
	_material.emission = Color(1, 0.9, 0.8)


func _choose_foe() -> void:
	foe = closest_in(&"reachable", global_position, AGGRO_RADIUS)
	if foe and _world.biome_at(foe.global_position) == WorldPlan.Biome.MARSH \
			and _flat(foe.global_position - global_position).length() > MARSH_AGGRO_RADIUS:
		foe = null
	var to_you := _flat(_you.global_position - global_position).length()
	if not _you.down and to_you < PLAYER_AGGRO_RADIUS and (not foe or to_you < _flat(foe.global_position - global_position).length()):
		foe = _you
	if not foe:
		if not beacon or not beacon.is_lit():
			beacon = site.nearest_fire(global_position)
		foe = beacon


func _wanted_velocity(delta: float) -> Vector3:
	var to := _flat(foe.global_position - global_position)
	if to.length() <= (BEACON_REACH if foe == beacon else REACH):
		_planted = true
		_strike(foe)
		return Vector3.ZERO
	_planted = false
	if _just_got_stuck(delta):
		_squeeze_time = SQUEEZE_TIME
	return _steer(foe.global_position, SPEED, 0.5)
