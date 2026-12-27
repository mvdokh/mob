class_name Worker
extends Unit
## One of your people. Left alone, they do what the foreman finds for them. Once you give
## one an order, they stick to it until it's done or you send them back to their own work.
## Give one a spear at the armory and they fight well but no longer work.

enum Order { HOLD, GO, FOLLOW, WORK, ATTACK, GATHER }
enum Gait { RUN, STROLL, FLEE }
enum Doing { FREE, FARMING, GATHERING, BUILDING, FIGHTING, GUARDING, YOURS }

const SPEED := 5.0
const STROLL_SPEED := 1.8
const CATCH_UP_SPEED := 9.0       ## Slightly faster than your sprint, so followers never get lost.
const CATCH_UP_DISTANCE := 6.0
const ARRIVE_DISTANCE := 0.35
const POST_SLACK := 1.0           ## Small shifts are ignored, so nobody fidgets.
const CROWDED_DISTANCE := 1.6     ## Close enough to stop if someone is standing on the spot.
const GUARD_RADIUS := 5.5         ## How far from their post people go to meet a raider.
const ARMED_GUARD_RADIUS := 11.0
const CHARGE_RADIUS := 4.0        ## Spears on the move fight anything this close.
const STORM_RADIUS := 7.0         ## Attackers deal with anyone this close before their real target.
const HUNT_RADIUS := 16.0         ## After a kill, attackers go on to anything this close.
const LINGER := 12.0              ## After an attack, how long they wait for another order.
const SHOOT_RANGE := 22.0
const SHOOT_DAMAGE := 2
const SHOOT_INTERVAL := 1.6
const RALLY_HASTE := 0.65
const CHOP_TIME := 4.0
const LOAD := 2                   ## Supplies in one bundle of wood or stone.
const GATHER_REACH := 1.3
const DROP_REACH := 4.8           ## How near the fire a bundle has to come.
const TUNICS: Array[Color] = [
	Color(0.83, 0.80, 0.72), Color(0.76, 0.69, 0.55), Color(0.66, 0.73, 0.60), Color(0.80, 0.66, 0.56),
]
const ARMED_COLOR := Color(0.38, 0.52, 0.72)
const ACCENT := Color(1.0, 0.70, 0.20)

var order := Order.HOLD
var gait := Gait.RUN
var auto := true                  ## Finds their own work. Your orders turn this off.
var target := Vector3.ZERO        ## Where this worker is heading, or the post they return to.
var station: Station              ## Where they work, or are on their way to work.
var site: Site
var armed := false
var perched := false              ## Up in a tower: can shoot, can't be reached.
var rallied := false              ## You're close by, so they fight faster.
var next_stroll := 0.0            ## When the foreman may send them wandering again.
var heals_fast := false           ## Herbs, or resting by your fire.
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
var _prey: Node3D                 ## Who, or which red fire, they were told to attack.
var _spot := Vector3.ZERO         ## The tree or rock they gather from.
var _chop_left := 0.0
var _linger := 0.0
var _color: Color = TUNICS.pick_random()

@onready var _ring: MeshInstance3D = $Ring
@onready var _target_ring: MeshInstance3D = $TargetRing


func _ready() -> void:
	super()
	add_to_group(&"workers")
	add_to_group(&"reachable")
	target = global_position
	max_health = 10
	health = max_health
	damage = 2
	_set_order(Order.HOLD)
	_refresh_look()


# --- Things they can be told to do ---

func go_to(point: Vector3, new_station: Station = null, how := Gait.RUN) -> void:
	_leave_station()
	station = new_station
	target = point
	_set_order(Order.GO)
	gait = how


func follow() -> void:
	_leave_station()
	target = global_position
	_set_order(Order.FOLLOW)


## Chase down a raider, or beat out a red fire, then deal with whoever is close by.
func attack(prey: Node3D) -> void:
	_leave_station()
	_prey = prey
	_set_order(Order.ATTACK)


func hold() -> void:
	_leave_station()
	target = global_position
	_set_order(Order.HOLD)


## Walk back and forth between a tree or rock and your fire, bringing supplies.
func gather(spot: Vector3) -> void:
	_leave_station()
	_spot = spot
	target = _world.walkable_point(spot.move_toward(Vector3.ZERO, 1.0))
	_chop_left = CHOP_TIME
	_set_order(Order.GATHER)


## Done with your order: back to finding their own work.
func dismiss() -> void:
	hold()
	auto = true


## Climb to a tower platform.
func perch(at: Vector3) -> void:
	perched = true
	remove_from_group(&"reachable")
	_agent.avoidance_enabled = false
	velocity = Vector3.ZERO
	_body.speed = 0.0
	global_position = at


func arm() -> void:
	armed = true
	max_health = 16
	health = max_health
	damage = 3
	_refresh_look()
	dismiss()


## A little hop and a wave, so you can see from a distance that the order landed.
func acknowledge() -> void:
	_body.wave()
	_restart_action()
	_action.tween_property(_body, "position:y", 0.10, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_action.tween_property(_body, "position:y", 0.0, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func cheer() -> void:
	_body.cheer(2.0)


## What this worker is up to, for the panel on the left.
func doing() -> Doing:
	if foe or order == Order.ATTACK:
		return Doing.FIGHTING
	if perched:
		return Doing.GUARDING
	if station:
		return Doing.FARMING if station is Farm and station.built else Doing.BUILDING
	if order == Order.GATHER:
		return Doing.GATHERING
	if not auto:
		return Doing.YOURS
	return Doing.GUARDING if armed else Doing.FREE


func is_after(prey: Node3D) -> bool:
	return order == Order.ATTACK and _prey == prey


## Waiting for your next order after an attack.
func is_lingering() -> bool:
	return _linger > 0.0


func is_carrying() -> bool:
	return _body.carrying


func gather_spot() -> Vector3:
	return _spot


func distance_to_target() -> float:
	return _flat(target - global_position).length()


func _set_order(new_order: Order) -> void:
	order = new_order
	gait = Gait.RUN
	_moving = order == Order.GO
	_slow_time = 0.0
	_linger = 0.0
	_think_wait = 0.0
	_body.carrying = false
	# Standing workers are solid. Moving ones steer around everything instead.
	collision_layer = 2 if order == Order.HOLD or order == Order.WORK else 0
	_target_ring.visible = order == Order.GO and not auto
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


# --- Fighting ---

## People at a post step out to meet raiders and come back. People at work only fight
## back when cornered. Sent somewhere, the unarmed run past raiders and spears fight
## through them. To pull spears out of a fight, have them follow you.
func _choose_foe() -> void:
	match order:
		Order.GO:
			foe = closest_in(&"raiders", global_position, CHARGE_RADIUS) if armed and gait != Gait.FLEE else null
		Order.WORK:
			foe = closest_in(&"raiders", global_position, SHOOT_RANGE if perched else REACH)
		Order.GATHER:
			foe = closest_in(&"raiders", global_position, REACH)
		Order.ATTACK:
			if not _can_attack(_prey):
				_prey = closest_in(&"raiders", global_position, HUNT_RADIUS)
			if not _prey:
				_prey = site.nearest_red_fire(global_position, HUNT_RADIUS)
			foe = closest_in(&"raiders", global_position, STORM_RADIUS)
			if not foe:
				foe = _prey
			if not foe:
				target = global_position
				_set_order(Order.HOLD)
				_linger = 0.0 if auto else LINGER
		_:
			var radius := ARMED_GUARD_RADIUS if armed else (REACH if auto else GUARD_RADIUS)
			foe = closest_in(&"raiders", target if armed or not auto else global_position, radius)


func _can_attack(prey: Node3D) -> bool:
	if not is_instance_valid(prey):
		return false
	return not prey.dead if prey is Unit else prey is Outpost and prey.red


func _recover_interval() -> float:
	return RECOVER_INTERVAL / 3.0 if heals_fast else RECOVER_INTERVAL


func _haste() -> float:
	return RALLY_HASTE if rallied else 1.0


# --- Moving and working ---

func _wanted_velocity(delta: float) -> Vector3:
	_planted = order == Order.HOLD or order == Order.WORK
	if foe:
		if perched:
			_shoot(foe)
			return Vector3.ZERO
		var reach := Beacon.HIT_REACH if foe is Beacon else REACH
		if _flat(foe.global_position - global_position).length() <= reach:
			_planted = true
			_strike(foe)
			return Vector3.ZERO
		_planted = false
		if _just_got_stuck(delta):
			_squeeze_time = SQUEEZE_TIME
		return _steer(foe.global_position, SPEED, 0.5)
	if order == Order.WORK:
		return Vector3.ZERO
	if order == Order.GATHER:
		return _gather(delta)
	if _linger > 0.0:
		_linger -= delta
		if _linger <= 0.0:
			dismiss()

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
	var top_speed := SPEED
	if order == Order.FOLLOW and distance > CATCH_UP_DISTANCE:
		top_speed = CATCH_UP_SPEED
	elif gait == Gait.STROLL:
		top_speed = STROLL_SPEED
	return _steer(target, minf(top_speed, maxf(distance * 4.0, 1.0)))


func _arrive() -> void:
	if station:
		_set_order(Order.WORK)
		face(station.global_position)
		station.arrive(self)
	else:
		target = global_position
		_set_order(Order.HOLD)
		if auto and not armed:
			face(site.beacon.global_position)


func _gather(delta: float) -> Vector3:
	if _body.carrying:
		if _flat(site.beacon.global_position - global_position).length() < DROP_REACH:
			site.earn(LOAD)
			Shapes.popup(get_parent(), "+%d" % LOAD, global_position + Vector3.UP * 2.0, ACCENT)
			gather(_spot)
			return Vector3.ZERO
	elif distance_to_target() < GATHER_REACH:
		_planted = true
		face(_spot)
		_chop_left -= delta
		if _chop_left <= 0.0:
			_body.carrying = true
			target = _world.walkable_point(_flat(global_position).normalized() * 3.0)
		return Vector3.ZERO
	if _just_got_stuck(delta):
		_squeeze_time = SQUEEZE_TIME
	return _steer(target, SPEED * (0.8 if _body.carrying else 0.9))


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
	_body.strike()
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
	_leave_station()
	super()


# --- Looks ---

func _update_pose() -> void:
	_body.dress(station is Farm, armed)
	_body.tool = _pick_tool()
	_body.act = _pick_act()


func _pick_tool() -> Puppet.Tool:
	if perched:
		return Puppet.Tool.BOW
	if armed:
		return Puppet.Tool.SPEAR
	if station and not station.built:
		return Puppet.Tool.HAMMER
	if station is Farm:
		return Puppet.Tool.HOE
	if order == Order.GATHER and not _body.carrying:
		return Puppet.Tool.AXE
	return Puppet.Tool.NONE


func _pick_act() -> Puppet.Act:
	if gait == Gait.FLEE and order == Order.GO:
		return Puppet.Act.NONE if armed else Puppet.Act.SCARED
	if foe:
		return Puppet.Act.AIM if perched else Puppet.Act.READY
	match order:
		Order.WORK:
			return station.act()
		Order.GATHER:
			return Puppet.Act.CHOP if not _body.carrying and distance_to_target() < GATHER_REACH else Puppet.Act.NONE
		Order.ATTACK:
			return Puppet.Act.READY
		Order.HOLD:
			if auto and not armed and _flat(global_position).length() < 9.0:
				return Puppet.Act.SIT
	return Puppet.Act.NONE


func _refresh_look() -> void:
	if not is_node_ready():
		return
	_ring.visible = selected or hovered
	_ring.transparency = 0.0 if selected else 0.6
	var base := ARMED_COLOR if armed else _color
	_material.albedo_color = base.lerp(ACCENT, 0.6 if selected else (0.2 if hovered else 0.0))
