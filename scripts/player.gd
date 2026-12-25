class_name Player
extends CharacterBody3D
## You: first-person movement, looking and fighting. Orders live in commander.gd.
## Raiders can knock you out, which costs you a few seconds and wakes you at home.

signal knocked_out

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const ACCELERATION := 45.0
const GRAVITY := 20.0
const MAX_PITCH := deg_to_rad(85)
const MAX_HEALTH := 14
const RECOVER_AFTER := 4.0         ## Seconds without being hit before you start to heal.
const RECOVER_INTERVAL := 0.4
const OUT_TIME := 3.0
const DAMAGE := 3
const SWING_INTERVAL := 0.5
const SWING_REACH := 3.0
const SWING_ANGLE := deg_to_rad(45)  ## How far to the side a raider can be.
const SPEAR_AT := Vector3(0.38, -0.36, -0.5)
const SHORE_LOOKAHEAD: Array[float] = [0.8, 1.6, 2.4]

@export var mouse_sensitivity := 0.0022
@export var world: World

var health := MAX_HEALTH
var down := false                  ## Knocked out.

var _cooldown := 0.0
var _unhurt_time := 0.0
var _spear := Node3D.new()
var _thrust: Tween
var _last_dry := Vector3.ZERO      ## Where to put you back if you slide into deep water.

@onready var camera: Camera3D = $Camera
@onready var _eye_height := camera.position.y
@onready var _home := global_position
@onready var _obstacle: NavigationObstacle3D = $Obstacle


func _ready() -> void:
	add_to_group(&"player")
	camera.add_child(_spear)
	_spear.position = SPEAR_AT
	_spear.rotation = Vector3(-PI / 2 + 0.06, 0.07, 0)  # Points forward, a little up and inward.
	for part: MeshInstance3D in [
		Shapes.cylinder(_spear, 0.018, 0.022, 1.7, Vector3.ZERO, Color(0.45, 0.34, 0.22)),
		Shapes.cylinder(_spear, 0.0, 0.05, 0.24, Vector3(0, 0.97, 0), Color(0.85, 0.87, 0.9)),
	]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not down:
		rotate_y(-event.screen_relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.screen_relative.y * mouse_sensitivity, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if down:
		return
	_cooldown -= delta
	_unhurt_time += delta
	if health < MAX_HEALTH and _unhurt_time > RECOVER_AFTER + RECOVER_INTERVAL:
		health += 1
		_unhurt_time = RECOVER_AFTER
	if Input.is_action_pressed("select_aimed") and raider_in_reach():
		swing()  # Hold the button to keep going.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := (SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED) * world.speed_at(global_position)
	var wanted := basis * Vector3(input.x, 0, input.y) * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	flat = _stay_ashore(flat)
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	if world.plan.sea_level - global_position.y > World.WADE_DEPTH + 0.2:
		global_position = _last_dry
		velocity = Vector3.ZERO
	elif is_on_floor():
		_last_dry = global_position
	_obstacle.velocity = Vector3(velocity.x, 0, velocity.z)  # Lets moving workers dodge you.


## The raider your spear would hit right now, if any.
func raider_in_reach() -> Raider:
	var best: Raider = null
	var best_angle := SWING_ANGLE
	var forward := -global_basis.z
	for raider: Raider in get_tree().get_nodes_in_group(&"raiders"):
		var to := raider.global_position - global_position
		if absf(to.y) > 2.0:
			continue
		to.y = 0
		if to.length() < SWING_REACH and forward.angle_to(to) < best_angle:
			best = raider
			best_angle = forward.angle_to(to)
	return best


func swing() -> void:
	if down or _cooldown > 0.0:
		return
	_cooldown = SWING_INTERVAL
	if _thrust:
		_thrust.kill()
	_thrust = create_tween()
	_thrust.tween_property(_spear, "position", SPEAR_AT + Vector3(-0.14, 0.06, -0.85), 0.07)
	_thrust.tween_property(_spear, "position", SPEAR_AT, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var raider := raider_in_reach()
	if raider:
		raider.take_damage(DAMAGE)


func take_damage(amount: int) -> void:
	if down:
		return
	health = maxi(0, health - amount)
	_unhurt_time = 0.0
	if health == 0:
		_fall()


func _fall() -> void:
	down = true
	knocked_out.emit()
	velocity = Vector3.ZERO
	_obstacle.velocity = Vector3.ZERO
	_spear.visible = false
	var fall := create_tween().set_parallel()
	fall.tween_property(camera, "position:y", 0.35, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(camera, "rotation:z", 1.2, 0.4)
	fall.chain().tween_interval(OUT_TIME)
	fall.chain().tween_callback(_wake)


func _wake() -> void:
	global_position = _home
	camera.position.y = _eye_height
	camera.rotation = Vector3.ZERO
	rotation.y = 0.0
	health = MAX_HEALTH
	_spear.visible = true
	down = false


## You can wade, but not swim. Slides along the shore instead of stopping dead.
func _stay_ashore(flat: Vector3) -> Vector3:
	if not _leads_too_deep(flat):
		return flat
	for along: Vector3 in [Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)]:
		if along.length() > 0.1 and not _leads_too_deep(along):
			return along
	return Vector3.ZERO


func _leads_too_deep(direction: Vector3) -> bool:
	return SHORE_LOOKAHEAD.any(func(d: float) -> bool: return world.too_deep(global_position + direction.normalized() * d))
