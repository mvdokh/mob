class_name Unit
extends CharacterBody3D
## Anything that walks and fights. Workers and raiders decide what they want in
## _choose_foe() and _wanted_velocity(); this does the moving, hitting and dying.

signal died(unit: Unit)

const ACCELERATION := 30.0
const GRAVITY := 20.0
const REACH := 1.9
const CLOSE := 1.1
const WAYPOINT_REACH := 0.7        ## How near a unit passes each point of its path.
const GOAL_REACH := 0.3
const STUCK_TIME := 0.7
const SEARCH_BUDGET := 2500        ## Microseconds each frame may spend on finding ways.
const LONGEST_WAIT := 0.4         ## Without a way to go, don't keep running blindly.
const SQUEEZE_TIME := 1.0
const LOST_TIME := 10.0           ## Getting nowhere for this long means it's wedged somewhere.
const LOST_DISTANCE := 2.0
const RECOVER_AFTER := 6.0        ## Seconds without being hit before wounds start to heal.
const RECOVER_INTERVAL := 3.0
const LIE_TIME := 5.0             ## How long the fallen lie there before they sink into the ground.
const THINK_INTERVAL := 0.1       ## Picking a target every frame would be wasted on a big crowd.

var max_health := 6
var health := 6
var damage := 1
var attack_interval := 1.2
var foe: Node3D                   ## A Unit, a Beacon, or you.
var dead := false

var _planted := false             ## Standing firm: others walk around, and nothing nudges it.
var _has_path := false            ## The agent's default target is the origin, a real place here.
static var _search_frame := 0
static var _search_time := 0
var _search_wait := 0.0
var _waited := 0.0                ## How long it's been waiting for its turn to find a way.
var _walks_straight := false      ## Heading right for its target, without a path.
var _walked_straight := false
var _slow_time := 0.0
var _squeeze_time := 0.0          ## While positive, walks straight past others instead of around.
var _lost_time := 0.0
var _lost_from := Vector3.INF
var _cooldown := 0.0
var _unhurt_time := 0.0
var _think_wait := randf() * THINK_INTERVAL
var _action: Tween
var _flash: Tween
var _material: StandardMaterial3D
var _heading := 0.0               ## Which way the body is turning to.

@onready var _agent: NavigationAgent3D = $Agent
@onready var _body: Puppet = $Body
@onready var _world: World = get_tree().get_first_node_in_group(&"world")


func _ready() -> void:
	floor_snap_length = 0.6  # Stay on the ground when walking downhill.
	floor_max_angle = deg_to_rad(65)  # Routes already avoid steep ground, so don't stop on a steep edge.
	_material = _body.tunic
	_material.emission = Color(1, 0.25, 0.15)
	_agent.velocity_computed.connect(_on_velocity_computed)
	_agent.path_search_max_polygons = 0  # The usual limit gives up halfway across the island.


func _choose_foe() -> void:
	pass


func _wanted_velocity(_delta: float) -> Vector3:
	return Vector3.ZERO


## What the body should look like it's doing.
func _update_pose() -> void:
	pass


## Seconds to heal one point.
func _recover_interval() -> float:
	return RECOVER_INTERVAL


## Multiplies the time between attacks. Lower is faster.
func _haste() -> float:
	return 1.0


## Chest height: what you aim at when pointing at someone.
func aim_center() -> Vector3:
	return global_position + Vector3.UP * 1.0


func face(point: Vector3) -> void:
	var to := _flat(point - global_position)
	if to.length() > 0.01:
		_heading = atan2(-to.x, -to.z)


func take_damage(amount: int) -> void:
	if dead:
		return
	health -= amount
	_unhurt_time = 0.0
	Sounds.play("hit", aim_center(), -2.0)
	if _flash:
		_flash.kill()
	_body.flinch()
	_material.emission_energy_multiplier = 1.0
	_flash = create_tween()
	_flash.tween_property(_material, "emission_energy_multiplier", 0.0, 0.25)
	if health <= 0:
		_die()


## The closest member of `group` to this unit, among those within `radius` of `center`.
func closest_in(group: StringName, center: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_distance := INF
	for other: Unit in get_tree().get_nodes_in_group(group):
		if _flat(other.global_position - center).length() > radius or not _can_choose(other):
			continue
		var distance := global_position.distance_squared_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	return best


## Whether someone in range is worth going after.
func _can_choose(_other: Unit) -> bool:
	return true


func _physics_process(delta: float) -> void:
	_body.rotation.y = lerp_angle(_body.rotation.y, _heading, 1.0 - exp(-11.0 * delta))
	_cooldown = maxf(0.0, _cooldown - delta)
	_unhurt_time += delta
	if _unhurt_time > RECOVER_AFTER + _recover_interval() and health < max_health:
		health += 1
		_unhurt_time = RECOVER_AFTER
	_think_wait -= delta
	if not is_instance_valid(foe) or (foe is Unit and foe.dead):
		foe = null
		_think_wait = 0.0
	if _think_wait <= 0.0:
		_think_wait = THINK_INTERVAL
		_choose_foe()
		_update_pose()
	_walks_straight = false
	var wanted := _wanted_velocity(delta)
	_get_unwedged(delta, wanted)
	_agent.avoidance_priority = 1.0 if _planted else 0.5
	_squeeze_time -= delta
	if _walks_straight or _walked_straight:
		# The agent ignores a velocity while it has no path, so tell the server itself. Once
		# more after stopping, or it would keep the last one.
		NavigationServer3D.agent_set_velocity(_agent.get_rid(), wanted)
		_walked_straight = _walks_straight
	elif not wanted.is_zero_approx() and (_agent.is_navigation_finished() or _squeeze_time > 0.0):
		# The agent stops moving us once its path ends, up to a meter early. Do the rest here.
		_on_velocity_computed(wanted)
	else:
		_agent.velocity = wanted


## Velocity that walks toward `point` along the navigation mesh. A little `slack`
## avoids finding a new path every frame when chasing something that moves.
func _steer(point: Vector3, speed: float, slack := 0.0) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO  # The navigation map isn't ready on the first frames.
	_search_wait -= get_physics_process_delta_time()
	var lost := _search_wait <= 0.0 and _agent.is_navigation_finished() and _flat(point - global_position).length() > CLOSE * 2.0
	if lost:
		_search_wait = randf_range(0.4, 0.7)  # A search across the island is too slow to repeat every frame.
	if not _has_path or lost or _agent.target_position.distance_to(point) > slack:
		if not _may_search():
			_waited += get_physics_process_delta_time()
			if _has_path and not _agent.is_navigation_finished():
				return _along_path(point, speed)  # The old way will do for now.
			return _flat(velocity) if _waited < LONGEST_WAIT else Vector3.ZERO
		_waited = 0.0
		var began := Time.get_ticks_usec()
		_agent.target_position = point
		_has_path = true
		_agent.get_next_path_position()  # This does the search.
		_search_time += Time.get_ticks_usec() - began
	return _along_path(point, speed)


func _along_path(point: Vector3, speed: float) -> Vector3:
	var next := _agent.get_next_path_position()
	# Paths can float a meter above a slope and the agent measures in 3D, so without this
	# units would stop right under a point they can never reach.
	var above := next.y - global_position.y
	_agent.path_desired_distance = Vector2(WAYPOINT_REACH, above).length()
	_agent.target_desired_distance = Vector2(GOAL_REACH, above).length()
	if _flat(point - global_position).length() < CLOSE:
		next = point  # The path counts as finished a little early, so walk the last bit directly.
	return _flat(next - global_position).normalized() * speed * _ground_speed()


## How much the ground here helps or slows this unit.
func _ground_speed() -> float:
	return _world.speed_at(global_position)


## Finding a way takes a while, so when a whole army gets an order they take turns.
static func _may_search() -> bool:
	var now := Engine.get_physics_frames()
	if now != _search_frame:
		_search_frame = now
		_search_time = 0
	return _search_time < SEARCH_BUDGET


## A last resort for anyone who wants to go somewhere, isn't in a fight or a crowd around a
## fire, and still gets nowhere: it takes one step along its way, through whatever's there.
func _get_unwedged(delta: float, wanted: Vector3) -> void:
	var is_waiting := wanted.is_zero_approx() or (foe and _flat(foe.global_position - global_position).length() < 8.0)
	if is_waiting or _lost_from == Vector3.INF or _flat(global_position - _lost_from).length() > LOST_DISTANCE:
		_lost_time = 0.0
		_lost_from = global_position
		return
	_lost_time += delta
	if _lost_time > LOST_TIME:
		_lost_time = 0.0
		global_position = _world.walkable_point(global_position + wanted.normalized() * LOST_DISTANCE)
		_has_path = false


## True once when a unit that wants to move has barely moved for a while.
func _just_got_stuck(delta: float) -> bool:
	_slow_time = _slow_time + delta if _flat(velocity).length() < 0.6 else 0.0
	if _slow_time < STUCK_TIME:
		return false
	_slow_time = 0.0
	return true


func _strike(target: Node3D) -> void:
	face(target.global_position)
	if _cooldown > 0.0:
		return
	_cooldown = attack_interval * _haste()
	_body.strike()
	Sounds.play("swing", aim_center(), -8.0, 4.0)
	target.take_damage(damage)


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if dead:
		return
	var delta := get_physics_process_delta_time()
	var wanted := Vector3.ZERO if _planted else _flat(safe_velocity)
	var flat := _flat(velocity).move_toward(wanted, ACCELERATION * delta)
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	_body.speed = flat.length()
	if global_position.y < _world.plan.sea_level - 1.0:  # Pushed off a sea cliff.
		global_position = _world.walkable_point(global_position)
	if flat.length() > 0.8:
		_heading = atan2(-flat.x, -flat.z)


func _die() -> void:
	dead = true
	foe = null
	for group in get_groups():
		remove_from_group(group)
	set_physics_process(false)
	collision_layer = 0
	_agent.avoidance_enabled = false
	died.emit(self)
	_restart_action()
	_body.collapse()
	_action.tween_interval(LIE_TIME)
	_action.tween_property(_body, "position:y", -0.6, 1.5)
	_action.tween_callback(queue_free)


func _restart_action() -> void:
	if _action:
		_action.kill()
	_body.position.y = 0.0
	_body.rotation.x = 0.0
	_action = create_tween()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
