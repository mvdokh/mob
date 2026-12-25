class_name Worker
extends Unit
## One of your people. Carries out a single order at a time: hold, go, follow, attack, or
## work at a station. Give one a spear at the armory and they fight well but no longer work.

enum Order { HOLD, GO, FOLLOW, WORK, ATTACK }
enum Doing { NOTHING, MOVING, WORKING, WAITING, FIGHTING }

const SPEED := 5.0
const CATCH_UP_SPEED := 9.0       ## Slightly faster than your sprint, so followers never get lost.
const CATCH_UP_DISTANCE := 6.0
const ARRIVE_DISTANCE := 0.35
const POST_SLACK := 1.0           ## Small shifts are ignored, so nobody fidgets.
const CROWDED_DISTANCE := 1.6     ## Close enough to stop if someone is standing on the spot.
const GUARD_RADIUS := 5.5         ## How far from their post people go to meet a raider.
const ARMED_GUARD_RADIUS := 9.0
const CHARGE_RADIUS := 4.0        ## Spears on the move fight anything this close.
const HUNT_RADIUS := 14.0         ## After a kill, attackers go on to anything this close.
const SHOOT_RANGE := 20.0
const SHOOT_DAMAGE := 2
const SHOOT_INTERVAL := 1.6
const RALLY_HASTE := 0.65

const BODY_COLOR := Color(0.80, 0.80, 0.78)
const ARMED_COLOR := Color(0.55, 0.63, 0.74)
const ACCENT := Color(1.0, 0.70, 0.20)

@export var number := 1

var order := Order.HOLD
var target := Vector3.ZERO        ## Where this worker is heading, or the post they return to.
var station: Station              ## Where they work, or are on their way to work.
var armed := false
var perched := false              ## Up in a tower: can shoot, can't be reached.
var rallied := false              ## You're close by, so they fight faster.
var heals_fast := false           ## The site has herbs.
var selected := false:
	set(value):
		selected = value
		_refresh_look()
var hovered := false:
	set(value):
		if hovered != value:
			hovered = value
			_refresh_look()

var _moving := false
var _prey: Unit                   ## Who they were told to attack.

@onready var _ring: MeshInstance3D = $Ring
@onready var _label: Label3D = $Number
@onready var _target_ring: MeshInstance3D = $TargetRing


func _ready() -> void:
	super()
	add_to_group(&"workers")
	add_to_group(&"reachable")
	_label.text = str(number)
	$Body/Spear.visible = false
	target = global_position
	_set_order(Order.HOLD)
	_refresh_look()


func go_to(point: Vector3, new_station: Station = null) -> void:
	_leave_station()
	station = new_station
	target = point
	_set_order(Order.GO)
	_acknowledge()


func follow() -> void:
	_leave_station()
	target = global_position
	_set_order(Order.FOLLOW)
	_acknowledge()


## Chase down `raider`, then whoever else is close by, then stay there.
func attack(raider: Unit) -> void:
	_leave_station()
	_prey = raider
	_set_order(Order.ATTACK)
	_acknowledge()


func hold() -> void:
	_leave_station()
	target = global_position
	_set_order(Order.HOLD)
	_acknowledge()


## Climb to a tower platform.
func perch(at: Vector3) -> void:
	perched = true
	remove_from_group(&"reachable")
	_agent.avoidance_enabled = false
	velocity = Vector3.ZERO
	global_position = at


func arm() -> void:
	armed = true
	max_health = 14
	health = max_health
	damage = 3
	$Body/Spear.visible = true
	_refresh_look()
	hold()


## What the roster shows this worker doing.
func doing() -> Doing:
	if foe:
		return Doing.FIGHTING
	match order:
		Order.HOLD: return Doing.NOTHING
		Order.WORK: return Doing.WAITING if station.is_waiting(self) else Doing.WORKING
	return Doing.MOVING


func distance_to_target() -> float:
	return _flat(target - global_position).length()


func _set_order(new_order: Order) -> void:
	order = new_order
	_moving = order == Order.GO
	_slow_time = 0.0
	# Standing workers are solid. Moving ones steer around everything instead.
	collision_layer = 2 if order == Order.HOLD or order == Order.WORK else 0
	_target_ring.visible = order == Order.GO
	_target_ring.global_position = target + Vector3.UP * 0.15


func _leave_station() -> void:
	_prey = null
	if perched:
		perched = false
		add_to_group(&"reachable")
		_agent.avoidance_enabled = true
		global_position = station.entry_point()
	if station:
		var old := station
		station = null
		old.release(self)


## People at a post step out to meet raiders and come back. People at work only fight
## back when cornered. Sent somewhere, the unarmed run past raiders and spears fight
## through them. To pull spears out of a fight, have them follow you.
func _choose_foe() -> void:
	match order:
		Order.GO:
			foe = closest_in(&"raiders", global_position, CHARGE_RADIUS) if armed else null
		Order.WORK:
			foe = closest_in(&"raiders", global_position, SHOOT_RANGE if perched else REACH)
		Order.ATTACK:
			if not is_instance_valid(_prey) or _prey.dead:
				_prey = closest_in(&"raiders", global_position, HUNT_RADIUS)
			foe = closest_in(&"raiders", global_position, REACH)
			if not foe:
				foe = _prey
			if not foe:
				target = global_position
				_set_order(Order.HOLD)
		_:
			foe = closest_in(&"raiders", target, ARMED_GUARD_RADIUS if armed else GUARD_RADIUS)


func _recover_interval() -> float:
	return RECOVER_INTERVAL / 3.0 if heals_fast else RECOVER_INTERVAL


func _haste() -> float:
	return RALLY_HASTE if rallied else 1.0


func _wanted_velocity(delta: float) -> Vector3:
	_planted = order == Order.HOLD or order == Order.WORK
	if foe:
		if perched:
			_shoot(foe)
			return Vector3.ZERO
		if _flat(foe.global_position - global_position).length() <= REACH:
			_planted = true
			_strike(foe)
			return Vector3.ZERO
		_planted = false
		if _just_got_stuck(delta):
			_squeeze_time = SQUEEZE_TIME
		return _steer(foe.global_position, SPEED, 0.5)
	if order == Order.WORK:
		return Vector3.ZERO

	var distance := distance_to_target()
	if order == Order.GO:
		if distance < ARRIVE_DISTANCE or _is_crowded_out(distance, delta):
			_arrive()
			return Vector3.ZERO
	else:
		if _moving and distance < ARRIVE_DISTANCE:
			_moving = false
		elif not _moving and distance > POST_SLACK:
			_moving = true
		if not _moving:
			return Vector3.ZERO
		_planted = false

	var top_speed := CATCH_UP_SPEED if order == Order.FOLLOW and distance > CATCH_UP_DISTANCE else SPEED
	return _steer(target, minf(top_speed, maxf(distance * 4.0, 1.0)))


func _arrive() -> void:
	if station:
		_set_order(Order.WORK)
		station.arrive(self)
	else:
		target = global_position
		_set_order(Order.HOLD)


## True when a worker is near its spot but can't get closer, so it should settle there.
## Farther away, being stuck means someone is in the way, so it squeezes past them.
func _is_crowded_out(distance: float, delta: float) -> bool:
	if not _just_got_stuck(delta):
		return false
	if distance < CROWDED_DISTANCE:
		return true
	_squeeze_time = SQUEEZE_TIME
	return false


func _shoot(raider: Unit) -> void:
	face(raider.global_position)
	if _cooldown > 0.0:
		return
	_cooldown = SHOOT_INTERVAL * _haste()
	var arrow := Shapes.box(get_parent(), Vector3(0.05, 0.05, 0.9), Vector3.ZERO, Color(0.25, 0.2, 0.15))
	arrow.global_position = global_position + Vector3.UP * 1.3
	var goal := raider.global_position + Vector3.UP
	arrow.look_at(goal)
	var tween := arrow.create_tween()
	tween.tween_property(arrow, "global_position", goal, arrow.global_position.distance_to(goal) / 45.0)
	tween.tween_callback(arrow.queue_free)
	raider.take_damage(SHOOT_DAMAGE)


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if not perched:
		super(safe_velocity)


func _die() -> void:
	_target_ring.visible = false
	_ring.visible = false
	_label.visible = false
	_leave_station()
	super()


## A quick hop, so you can see from a distance that the order landed.
func _acknowledge() -> void:
	_restart_action()
	_action.tween_property(_body, "position:y", 0.35, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_action.tween_property(_body, "position:y", 0.0, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _refresh_look() -> void:
	if not is_node_ready():
		return
	_ring.visible = selected or hovered
	_ring.transparency = 0.0 if selected else 0.6
	_label.modulate = ACCENT if selected else Color.WHITE
	var base := ARMED_COLOR if armed else BODY_COLOR
	_material.albedo_color = base.lerp(ACCENT, 0.55 if selected else (0.2 if hovered else 0.0))
