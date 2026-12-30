class_name Player
extends CharacterBody3D
## You: first-person movement, looking and fighting. Orders live in commander.gd.
## Raiders can knock you out, which costs you a few seconds and wakes you at home.

signal knocked_out
signal refused(text: String)       ## Why something in your hands didn't work.
signal collected(item: int)
signal traveled

## The same on any ground, for as long as you like.
const WALK_SPEED := 5.5
const SPRINT_SPEED := 9.0
const BOOTS_SPEED := 11.5
const JUMP_SPEED := 7.2            ## About 1.3 m high.
const JUMP_MEMORY := 0.12          ## Pressing a moment too early or too late still counts.
const HARD_LANDING := 9.0
const FUEL := 4.0                  ## Seconds of flying. It comes back while you stand on something.
const REFUEL := 2.2
const IGNITION := 0.16             ## A short press is just a jump.
const THRUST := 30.0
const RISE_SPEED := 7.5
const FLY_SPEED := 12.5
const ALOFT := 1.6                 ## This far above the ground, raiders can't reach you.
const OVER_WATER := 0.8
const ACCELERATION := 45.0
const GRAVITY := 20.0
const MAX_PITCH := deg_to_rad(85)
const MAX_HEALTH := 14
const RECOVER_AFTER := 4.0         ## Seconds without being hit before you start to heal.
const RECOVER_INTERVAL := 0.4
const OUT_TIME := 3.0
const SWING_REACH := 3.0
const SWING_ANGLE := deg_to_rad(45)  ## How far to the side a raider can be.
const FIRE_REACH := 3.6
const BUTT_DAMAGE := 2             ## Hitting someone with a gun instead of firing it.
const NATURE_REACH := 3.0
const HITS_PER_LOAD := 3           ## Hits on a tree or rock for each bundle of supplies.
const BUILD_PER_HIT := 0.2
const MEND_PER_HIT := 4
const REFILL_REACH := 7.0          ## The spear rack at home also refills your bullets,
const REFILL_TO := 12              ## up to this many.
const REFILL_TIME := 0.5
const MOST_BOMBS := 3
const BOMB_TIME := 8.0             ## The armory makes you one this often.
const THROW_SPEED := 19.0
const ROCKET_SPEED := 46.0
const SWEEP_ANGLE := deg_to_rad(65)
const FIGHT_TIME := 5.0            ## How long free fighters nearby keep helping you.
const ZOOM_FOV := 16.0
const DANGER := 24.0               ## No slipping away with raiders this close.
const COMPANY := 40.0              ## Whoever follows you, or is selected, comes along from this near.
## For each thing you can hold: damage, seconds between uses, and for whatever shoots, its
## range, how many shots at once, and how far they spread.
const STATS := {
	Items.Kind.SPEAR: {damage = 3, wait = 0.5},
	Items.Kind.AXE: {damage = 5, wait = 0.7},
	Items.Kind.PICKAXE: {damage = 4, wait = 0.7},
	Items.Kind.HAMMER: {damage = 3, wait = 0.5},
	Items.Kind.BOW: {damage = 5, wait = 0.95, reach = 55.0, shots = 1, spread = 0.0, sound = "bow"},
	Items.Kind.PISTOL: {damage = 5, wait = 0.42, reach = 45.0, shots = 1, spread = 0.010, sound = "pistol"},
	Items.Kind.RIFLE: {damage = 14, wait = 1.5, reach = 140.0, shots = 1, spread = 0.0, sound = "rifle"},
	Items.Kind.SHOTGUN: {damage = 3, wait = 1.0, reach = 20.0, shots = 7, spread = 0.075, sound = "shotgun"},
	Items.Kind.SWORD: {damage = 5, wait = 0.48, sweeps = true},
	Items.Kind.BOMBS: {damage = 10, wait = 0.8},
	Items.Kind.LAUNCHER: {damage = 14, wait = 1.6},
}
## Where each one is held in front of you, and how it's turned.
const HOLDS := {
	Items.Kind.SPEAR: [Vector3(0.34, -0.33, -0.42), Vector3(0.06, 0.07, 0.0)],
	Items.Kind.AXE: [Vector3(0.36, -0.44, -0.55), Vector3(0.95, 0.22, 0.12)],
	Items.Kind.PICKAXE: [Vector3(0.36, -0.46, -0.58), Vector3(0.90, 0.22, 0.12)],
	Items.Kind.HAMMER: [Vector3(0.33, -0.33, -0.55), Vector3(0.85, 0.20, 0.10)],
	Items.Kind.BOW: [Vector3(0.20, -0.20, -0.62), Vector3(0.0, 0.05, -0.38)],
	Items.Kind.PISTOL: [Vector3(0.22, -0.21, -0.50), Vector3(0.0, 0.03, 0.0)],
	Items.Kind.RIFLE: [Vector3(0.19, -0.22, -0.34), Vector3(0.0, 0.03, 0.0)],
	Items.Kind.SHOTGUN: [Vector3(0.19, -0.22, -0.34), Vector3(0.0, 0.03, 0.0)],
	Items.Kind.SWORD: [Vector3(0.33, -0.28, -0.58), Vector3(0.75, 0.28, 0.10)],
	Items.Kind.BOMBS: [Vector3(0.32, -0.33, -0.74), Vector3(0.10, 0.0, 0.0)],
	Items.Kind.LAUNCHER: [Vector3(0.30, -0.25, -0.62), Vector3(0.02, 0.05, 0.0)],
}
## Where your hands go on each: the place, how the hand is turned, which way the arm runs back
## toward you, and whether it's the left one.
const GRIPS := {
	Items.Kind.SPEAR: [[Vector3(0, 0, -0.25), Vector3.ZERO, Vector3(0.16, -0.22, 0.45), false]],
	Items.Kind.AXE: [[Vector3(0, 0, -0.17), Vector3.ZERO, Vector3(0.24, -0.26, 0.45), false]],
	Items.Kind.PICKAXE: [[Vector3(0, 0, -0.18), Vector3.ZERO, Vector3(0.24, -0.26, 0.45), false]],
	Items.Kind.HAMMER: [[Vector3(0, 0, -0.06), Vector3.ZERO, Vector3(0.24, -0.26, 0.45), false]],
	Items.Kind.SWORD: [[Vector3(0, 0, 0.0), Vector3.ZERO, Vector3(0.24, -0.26, 0.45), false]],
	Items.Kind.BOW: [
		[Vector3(0, 0, -0.006), Vector3(PI / 2.0, PI, 0), Vector3(-0.10, -0.30, 0.42), true],
		[Vector3(0.004, 0.004, 0.186), Vector3(0.15, 0, -0.5), Vector3(0.18, -0.24, 0.42), false],
	],
	Items.Kind.PISTOL: [[Vector3(0, -0.042, 0.030), Vector3(1.15, 0, 0), Vector3(0.10, -0.20, 0.45), false]],
	Items.Kind.RIFLE: [
		[Vector3(0, 0.0, 0.130), Vector3(0.35, 0, 0), Vector3(0.12, -0.26, 0.42), false],
		[Vector3(0, 0.004, -0.30), Vector3(0, 0, 0.9), Vector3(-0.26, -0.30, 0.42), true],
	],
	Items.Kind.SHOTGUN: [
		[Vector3(0, 0.0, 0.130), Vector3(0.35, 0, 0), Vector3(0.12, -0.26, 0.42), false],
		[Vector3(0, 0.004, -0.24), Vector3(0, 0, 0.9), Vector3(-0.26, -0.30, 0.42), true],
	],
	Items.Kind.BOMBS: [[Vector3(0, -0.020, -0.030), Vector3(0.2, 0, -1.2), Vector3(0.10, -0.24, 0.42), false]],
	Items.Kind.LAUNCHER: [
		[Vector3(0, -0.048, 0.020), Vector3(1.30, 0, 0), Vector3(0.10, -0.24, 0.42), false],
		[Vector3(0, -0.044, -0.32), Vector3(1.45, 0, 0), Vector3(-0.26, -0.28, 0.42), true],
	],
}
const CHOPPERS: Array[int] = [Items.Kind.AXE, Items.Kind.PICKAXE, Items.Kind.HAMMER]
const TORCH_AT := Vector3(-0.50, -0.43, -0.85)
const SHORE_LOOKAHEAD: Array[float] = [0.8, 1.6, 2.4]

@export var mouse_sensitivity := 0.0022
@export var world: World
@export var site: Site

var health := MAX_HEALTH
var down := false                  ## Knocked out.
var owned: Array[int] = [Items.Kind.SPEAR]
var tool: int = Items.Kind.SPEAR   ## What's in your hands.
var bullets := 0
var bombs := 0
var fuel := FUEL
var flying := false
var mouse_speed := 1.0             ## From the settings.
var view := 62.0                   ## The camera's angle when not zoomed in.

var _cooldown := 0.0
var _resting: Dictionary[int, int] = {}  ## When each tool you put away can be used again.
var _unhurt_time := 0.0
var _hand := Node3D.new()
var _model: Node3D
var _since_use := 10.0
var _drawn := 1.0                  ## 0 while switching, 1 with the tool up.
var _sway := Vector2.ZERO
var _loads := 0                    ## Hits so far on trees and rocks.
var _refill := 0.0
var _fight := 0.0
var _torch: Torch                  ## In your left hand, when it gets dark.
var _raised := 0.0
var _walked := 0.0                ## Meters since your last footstep.
var reading := false              ## The map is open, so the mouse isn't for hitting.
var _bomb_wait := BOMB_TIME
var _dents := 0                    ## Damage your armor has yet to let through.
var _shake := 0.0
var _roar: AudioStreamPlayer
var _flames: CPUParticles3D
var _glow: OmniLight3D
var _since_floor := 0.0
var _jump_asked := 0.0
var _last_dry := Vector3.ZERO      ## Where to put you back if you slide into deep water.

@onready var camera: Camera3D = $Camera
@onready var _eye_height := camera.position.y
@onready var home := global_position
@onready var _obstacle: NavigationObstacle3D = $Obstacle


func _ready() -> void:
	add_to_group(&"player")
	view = camera.fov
	camera.add_child(_hand)
	_show_tool()
	_torch = Torch.held(camera, 14.0, 1.8, false)
	_torch.position = TORCH_AT
	_torch.scale = Vector3.ONE * 0.42
	_torch.rotation.z = -0.10


func _process(delta: float) -> void:
	_raised = move_toward(_raised, 1.0 if Weather.dark > 0.4 and not down else 0.0, delta * 1.5)
	_torch.lit = _raised > 0.0
	_pose_hand(delta)
	var wanted_fov := ZOOM_FOV if is_zoomed() else view + (5.0 if flying else 0.0)
	_show_flight(delta)
	camera.fov = lerpf(camera.fov, wanted_fov, 1.0 - exp(-14.0 * delta))
	_torch.position = TORCH_AT + Vector3.DOWN * 0.7 * (1.0 - smoothstep(0.0, 1.0, _raised)) + Vector3.UP * 0.012 * sin(_walked * 3.6)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not down:
		var turn: Vector2 = event.screen_relative * mouse_sensitivity * mouse_speed * (camera.fov / view)
		rotate_y(-turn.x)
		camera.rotation.x = clampf(camera.rotation.x - turn.y, -MAX_PITCH, MAX_PITCH)
		_sway = (_sway + turn * 0.35).limit_length(0.09)


func _physics_process(delta: float) -> void:
	if down:
		return
	_cooldown -= delta
	_unhurt_time += delta
	_fight -= delta
	_refill_bullets(delta)
	_refill_bombs(delta)
	if health < MAX_HEALTH and _unhurt_time > RECOVER_AFTER + RECOVER_INTERVAL:
		health += 1
		_unhurt_time = RECOVER_AFTER
	if Input.is_action_pressed("select_aimed") and not reading and (target_in_reach() or tool in CHOPPERS and _since_use < 1.0):
		swing()  # Hold the button to keep going.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := sprint_speed() if Input.is_action_pressed("sprint") else WALK_SPEED
	if flying:
		speed = FLY_SPEED
	var wanted := basis * Vector3(input.x, 0, input.y) * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	if is_on_floor() or global_position.y < world.plan.sea_level + OVER_WATER:
		flat = _stay_ashore(flat)
	var falling := velocity.y
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, flat.z)
	_jump(delta)
	_fly(delta)
	var was_in_air := not is_on_floor()
	move_and_slide()
	if was_in_air and is_on_floor():
		_land(-falling)
	if world.plan.sea_level - global_position.y > World.WADE_DEPTH + 0.2:
		global_position = _last_dry
		velocity = Vector3.ZERO
	elif is_on_floor():
		_last_dry = global_position
	_step(delta)
	_obstacle.velocity = Vector3(velocity.x, 0, velocity.z)  # Lets moving workers dodge you.


func _jump(delta: float) -> void:
	_since_floor = 0.0 if is_on_floor() else _since_floor + delta
	_jump_asked = JUMP_MEMORY if Input.is_action_just_pressed("jump") else _jump_asked - delta
	if _jump_asked > 0.0 and _since_floor < JUMP_MEMORY:
		velocity.y = JUMP_SPEED
		_jump_asked = 0.0
		_since_floor = JUMP_MEMORY  # Not twice in the air.
		Sounds.play("step", Vector3.INF, -9.0)


## Hold the jump key, in the air or right after jumping, and the jetpack lifts you.
func _fly(delta: float) -> void:
	var wants := Items.Kind.JETPACK in owned and Input.is_action_pressed("jump")
	if is_on_floor() and velocity.y <= 0.0:
		flying = false
		fuel = minf(FUEL, fuel + REFUEL * delta)
	elif flying or (wants and fuel > 0.3 and _since_floor > JUMP_MEMORY + IGNITION):
		flying = wants and fuel > 0.0
	if flying:
		fuel = maxf(0.0, fuel - delta)
		velocity.y = move_toward(velocity.y + GRAVITY * delta, RISE_SPEED, THRUST * delta)


## Out of raiders' reach: in the air, upstairs or on a roof.
func is_aloft() -> bool:
	return global_position.y - world.plan.height_at(global_position.x, global_position.z) > ALOFT


## Something big happened nearby.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


## The flame under you, its light and its roar.
func _show_flight(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.9)
	var rattle := _shake * _shake * 0.10 + (0.004 if flying else 0.0)
	camera.h_offset = randf_range(-rattle, rattle)
	camera.v_offset = randf_range(-rattle, rattle)
	if not Items.Kind.JETPACK in owned:
		return
	if not _roar:
		_roar = Sounds.roar()
		add_child(_roar)
		_flames = _make_flames()
		add_child(_flames)
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.62, 0.28)
		_glow.omni_range = 9.0
		_glow.position = Vector3(0, 0.3, 0.3)
		add_child(_glow)
	_flames.emitting = flying
	_glow.visible = flying
	_glow.light_energy = randf_range(1.4, 2.4)
	var loudness := lerpf(db_to_linear(_roar.volume_db), 0.5 if flying else 0.0, 1.0 - exp(-14.0 * delta))
	_roar.volume_db = linear_to_db(maxf(0.001, loudness))
	if Sounds.enabled and _roar.playing != (loudness > 0.01):
		_roar.playing = loudness > 0.01


func _make_flames() -> CPUParticles3D:
	var flames := CPUParticles3D.new()
	flames.emitting = false
	flames.amount = 56
	flames.lifetime = 0.6
	flames.position = Vector3(0, 0.75, 0.32)
	flames.direction = Vector3.DOWN
	flames.spread = 6.0
	flames.initial_velocity_min = 7.0
	flames.initial_velocity_max = 10.0
	flames.gravity = Vector3.UP * 5.0
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.0
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.25))
	swell.add_point(Vector2(1.0, 1.0))
	flames.scale_amount_curve = swell
	flames.color_ramp = Gradient.new()
	flames.color_ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.34, 0.48, 1.0])
	flames.color_ramp.colors = PackedColorArray([Color(0.70, 0.84, 1.0, 0.9), Color(1.0, 0.74, 0.26, 0.85), Color(1.0, 0.36, 0.08, 0.45), Color(0.42, 0.40, 0.39, 0.12), Color(0.40, 0.40, 0.40, 0.0)])
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 0.42
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = Textures.puff()
	card.material = paint
	flames.mesh = card
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return flames


## Your knees give a little.
func _land(speed: float) -> void:
	if speed > 2.0:
		camera.position.y -= 0.022 * minf(speed, HARD_LANDING)
		_walked = 0.0
		Sounds.play("step", Vector3.INF, -11.0 + minf(speed, HARD_LANDING) * 0.7)


## Your footsteps, and a slight bob to match.
func _step(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and pace > 0.5:
		_walked += pace * delta
	var stride := 1.7 + pace * 0.12
	if _walked > stride:
		_walked = 0.0
		Sounds.play("step", Vector3.INF, -13.0)
	var bob := -0.035 * sin(PI * _walked / stride) if pace > 0.5 else 0.0
	camera.position.y = lerpf(camera.position.y, _eye_height + bob, 1.0 - exp(-18.0 * delta))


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


## What a hit would land on: a raider first, or else a red fire.
func target_in_reach() -> Node3D:
	var raider := raider_in_reach()
	if raider:
		return raider
	var fire := site.nearest_red_fire(global_position, FIRE_REACH + 1.0)
	if fire:
		var to := fire.global_position - global_position
		to.y = 0
		if to.length() < FIRE_REACH and (-global_basis.z).angle_to(to) < SWING_ANGLE:
			return fire
	return null


## A cold fire close enough to light with your own hands.
func cold_fire_in_reach() -> Outpost:
	var fire := site.nearest_cold_fire(global_position)
	if not fire:
		return null
	var to := fire.global_position - global_position
	to.y = 0
	return fire if to.length() < FIRE_REACH and (-global_basis.z).angle_to(to) < SWING_ANGLE else null


func sprint_speed() -> float:
	return BOOTS_SPEED if Items.Kind.BOOTS in owned else SPRINT_SPEED


func is_zoomed() -> bool:
	return Items.Kind.SPYGLASS in owned and not down and Input.is_physical_key_pressed(KEY_Z)


# --- What's in your hands ---

func collect(item: int) -> void:
	if not item in owned:
		owned.append(item)
		owned.sort()
	if Items.is_gun(item) and bullets < REFILL_TO:
		bullets = REFILL_TO  # Found loaded, with a few to spare.
	if Items.uses_bombs(item):
		bombs = MOST_BOMBS
	if Items.is_held(item):
		hold(item)
	collected.emit(item)


func hold(item: int) -> void:
	if item in owned and Items.is_held(item) and item != tool:
		_resting[tool] = Time.get_ticks_msec() + int(_cooldown * 1000)
		tool = item
		_cooldown = maxf(0.25, (_resting.get(item, 0) - Time.get_ticks_msec()) / 1000.0)
		_drawn = 0.0
		_since_use = 10.0
		_show_tool()


## The next or previous thing you can hold.
func cycle(step: int) -> void:
	var held := owned.filter(Items.is_held)
	hold(held[posmod(held.find(tool) + step, held.size())])


## You hit someone, or someone hit you, a moment ago.
func is_fighting() -> bool:
	return not down and (_fight > 0.0 or _unhurt_time < 3.0)


func just_swung() -> bool:
	return _since_use < 0.4


func has_gun() -> bool:
	return owned.any(Items.is_gun)


## Out of the way on the start screen.
func show_hand(on: bool) -> void:
	_hand.visible = on


func heal() -> void:
	if not down:
		health = MAX_HEALTH


## Uses whatever you're holding on whatever is in front of you.
func swing() -> void:
	if down or _cooldown > 0.0:
		return
	var stats: Dictionary = STATS[tool]
	var target := target_in_reach()
	if stats.has("shots") and not target is Outpost:
		if not Items.is_gun(tool) or bullets > 0:
			_shoot(stats)
			return
		if not target:
			_cooldown = 0.3
			Sounds.play("empty")
			refused.emit("No bullets")
			return
	if Items.uses_bombs(tool) and not target is Outpost:
		if bombs > 0:
			_launch(stats)
			return
		if not target:
			_cooldown = 0.3
			Sounds.play("empty")
			refused.emit("No bombs")
			return
	_cooldown = stats.wait
	_since_use = 0.0
	Sounds.play("swing", Vector3.INF, -8.0)
	if stats.has("sweeps") and target is Raider:
		_sweep(target, stats.damage)
	if target is Raider:
		_fight = FIGHT_TIME
	if target:
		target.take_damage(BUTT_DAMAGE if stats.has("shots") or Items.uses_bombs(tool) else stats.damage)
	elif tool == Items.Kind.AXE:
		_gather_by_hand(world.plan.trees, "chop", 2)
	elif tool == Items.Kind.PICKAXE:
		_gather_by_hand(world.plan.rocks, "mine", 3)
	elif tool == Items.Kind.HAMMER:
		_build_by_hand()


## Every few hits on a tree or rock bring in some supplies.
func _gather_by_hand(places: PackedVector3Array, sound: String, amount: int) -> void:
	for at in places:
		if not _is_before_you(at, NATURE_REACH):
			continue
		Sounds.play(sound, at + Vector3.UP)
		_loads += 1
		if _loads % HITS_PER_LOAD == 0:
			site.earn(amount)
			Shapes.popup(get_parent(), "+%d" % amount, at + Vector3.UP * 2.0, Worker.ACCENT)
		return


## Hammers on a plot until it's built, or mends one of your fires.
func _build_by_hand() -> void:
	for station: Station in site.get_children().filter(func(n) -> bool: return n is Station and not n is Building):
		if not _is_before_you(station.global_position, station.radius() + 2.2):
			continue
		var fire := station as Beacon
		if not station.built and not fire:
			if station.build_by_hand(BUILD_PER_HIT):
				Sounds.play("hammer", station.global_position + Vector3.UP)
			else:
				refused.emit("Need %d" % station.price())
			return
		if fire and fire.is_lit() and fire.health < fire.full_health:
			fire.health = mini(fire.full_health, fire.health + MEND_PER_HIT)
			Sounds.play("hammer", fire.global_position + Vector3.UP)
			return


func _is_before_you(at: Vector3, reach: float) -> bool:
	var to := at - global_position
	to.y = 0
	return to.length() < reach and (-global_basis.z).angle_to(to) < SWING_ANGLE


## Everyone else in front of you gets it too.
func _sweep(first: Raider, harm: int) -> void:
	for raider: Raider in get_tree().get_nodes_in_group(&"raiders"):
		var to := raider.global_position - global_position
		if raider != first and absf(to.y) < 2.0 and Vector2(to.x, to.z).length() < SWING_REACH and (-global_basis.z).angle_to(to * Vector3(1, 0, 1)) < SWEEP_ANGLE:
			raider.take_damage(harm)


## Throws a bomb, or fires it as a rocket.
func _launch(stats: Dictionary) -> void:
	_cooldown = stats.wait
	_since_use = 0.0
	bombs -= 1
	_fight = FIGHT_TIME
	var way := -camera.global_basis.z
	var is_rocket := tool == Items.Kind.LAUNCHER
	var from := camera.global_position + way * 0.6 + camera.global_basis.x * 0.15
	if is_rocket:
		var far := camera.global_position + way * _wall_ahead(camera.global_position, way, 200.0)
		Bomb.launch(get_parent(), from, (far - from).normalized() * ROCKET_SPEED, stats.damage, true)
		Sounds.play("rifle", Vector3.INF, -6.0)
		Shots.flash(get_parent(), from + way * 0.5, 1.0)
		shake(0.4)
	else:
		Bomb.launch(get_parent(), from, (way + Vector3.UP * 0.22) * THROW_SPEED + velocity * 0.6, stats.damage, false)
		Sounds.play("swing", Vector3.INF, -4.0)


func _refill_bombs(delta: float) -> void:
	if bombs >= MOST_BOMBS or not owned.any(Items.uses_bombs):
		return
	var rack := site.get_node_or_null("Armory") as Armory
	if rack and rack.global_position.distance_to(global_position) < REFILL_REACH:
		_bomb_wait -= delta
		if _bomb_wait <= 0.0:
			_bomb_wait = BOMB_TIME
			bombs += 1
			Sounds.play("load", Vector3.INF, -10.0)


func _shoot(stats: Dictionary) -> void:
	_cooldown = stats.wait
	_since_use = 0.0
	if Items.is_gun(tool):
		bullets -= 1
	Sounds.play(stats.sound, Vector3.INF, -3.0)
	var from := camera.global_position
	var muzzle := _hand.global_transform * Vector3(0, 0.05, -0.5)
	for i: int in stats.shots:
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * float(stats.spread)
		var way := (camera.global_basis * Vector3(off.x, off.y, -1.0)).normalized()
		var end: float = _wall_ahead(from, way, stats.reach)
		var hit := _raider_along(from, way, end)
		if hit:
			end = from.distance_to(hit.aim_center())
			hit.take_damage(stats.damage)
			hit.provoke()
			_fight = FIGHT_TIME
		if tool == Items.Kind.BOW:
			Shots.arrow(get_parent(), muzzle, from + way * end)
		else:
			Shots.tracer(get_parent(), muzzle, from + way * end, not hit)
	if tool != Items.Kind.BOW:
		Shots.flash(get_parent(), muzzle, 1.0)
		camera.rotation.x = minf(MAX_PITCH, camera.rotation.x + (0.012 if tool == Items.Kind.PISTOL else 0.035))


func _wall_ahead(from: Vector3, way: Vector3, reach: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + way * reach, World.LAYER | World.PROP_LAYER | Station.SOLID_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(hit.position) if hit else reach


## The first raider a shot would hit. It gets a little easier with distance.
func _raider_along(from: Vector3, way: Vector3, reach: float) -> Raider:
	var best: Raider = null
	for raider: Raider in get_tree().get_nodes_in_group(&"raiders"):
		for height: float in [0.35, 0.95, 1.5]:
			var to := raider.global_position + Vector3.UP * height - from
			var along := to.dot(way)
			if along > 0.0 and along < reach and (to - way * along).length() < 0.42 + along * 0.007:
				best = raider
				reach = along
	return best


## Whether what you're pointing at is in range of what you're holding.
func raider_in_sight() -> bool:
	var stats: Dictionary = STATS[tool]
	if down or not stats.has("shots"):
		return false
	var from := camera.global_position
	var way := -camera.global_basis.z
	return _raider_along(from, way, _wall_ahead(from, way, stats.reach)) != null


func _refill_bullets(delta: float) -> void:
	_refill -= delta
	if _refill > 0.0 or bullets >= REFILL_TO or not has_gun():
		return
	_refill = REFILL_TIME
	var rack := site.get_node_or_null("Armory") as Armory
	if rack and rack.global_position.distance_to(global_position) < REFILL_REACH:
		bullets += 1
		Sounds.play("load", Vector3.INF, -12.0)


func _show_tool() -> void:
	if _model:
		_model.queue_free()
	_model = Items.model(_hand, tool)
	for grip: Array in GRIPS[tool]:
		_add_arm(_model, grip[0], grip[1], grip[2], grip[3])
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A hand around the handle, turned to fit it, and an arm running back toward you.
func _add_arm(holder: Node3D, at: Vector3, turn: Vector3, back: Vector3, left: bool) -> void:
	var fist := Kit.show(holder, ItemPlans.fist(left))
	fist.transform = Transform3D(Basis.from_euler(turn), at)
	# Around an upright handle, your wrist is behind it. Along a level one, it's at the near end.
	var wrist := Vector3(0.033, 0.010, 0.026) if absf(turn.x) > 0.8 else Vector3(0.030, -0.026, 0.050)
	if left:
		wrist.x = -wrist.x
	var arm := Kit.show(holder, ItemPlans.sleeve())
	var way := Basis.from_euler(HOLDS[tool][1]).inverse() * back.normalized()
	arm.transform = Transform3D(Basis.looking_at(-way), fist.transform * wrist)


## Swinging, recoil, reloading, and the small movements of walking and looking around.
func _pose_hand(delta: float) -> void:
	_since_use += delta
	_drawn = move_toward(_drawn, 1.0, delta * 4.5)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	var at: Vector3 = HOLDS[tool][0]
	var turn: Vector3 = HOLDS[tool][1]
	var stats: Dictionary = STATS[tool]
	var t := _since_use
	if stats.has("shots"):
		var kick := exp(-t * 11.0) if t < 1.0 else 0.0
		at += Vector3(0, 0.02, 0.13) * kick
		turn.x += (0.10 if tool == Items.Kind.BOW else 0.34) * kick
		var share: float = clampf((t - 0.25) / maxf(stats.wait - 0.35, 0.01), 0.0, 1.0)
		if stats.wait > 0.6 and share < 1.0:  # Loading the next one.
			var tip := sin(PI * share)
			turn += Vector3(-0.35, 0.10, 0.45) * tip * (0.4 if tool == Items.Kind.BOW else 1.0)
			at += Vector3(-0.03, -0.09, 0.05) * tip
	elif tool == Items.Kind.SWORD:  # A wide cut from right to left.
		var cut := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.24, 0.48, t))
		var across := lerpf(-1.0, 1.0, smoothstep(0.02, 0.20, t))
		turn += Vector3(-0.70, across * 1.15, 0.85) * cut
		at += Vector3(-0.24 - across * 0.24, 0.12, -0.24) * cut
	elif tool == Items.Kind.BOMBS:  # Out of sight for a moment after throwing, or with none left.
		var gone := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.45, 0.80, t)) if bombs > 0 else 1.0
		at += Vector3(-0.10, -0.55, -0.20) * gone
	elif tool == Items.Kind.LAUNCHER:
		var kick := exp(-t * 7.0) if t < 1.5 else 0.0
		at += Vector3(0, 0.03, 0.20) * kick
		turn.x += 0.22 * kick
	elif tool in CHOPPERS:
		var up := smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.07, 0.15, t))
		var struck := smoothstep(0.07, 0.15, t) * (1.0 - smoothstep(0.20, 0.55, t))
		turn.x += 0.55 * up - 1.35 * struck
		turn.y += 0.35 * struck
		at += Vector3(0.04, 0.10, 0.05) * up + Vector3(-0.22, 0.06, -0.28) * struck
	else:
		var out := smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.07, 0.30, t))
		at += Vector3(-0.14, 0.06, -0.85) * out
	var pace := Vector2(velocity.x, velocity.z).length()
	var step := _walked * 3.6
	at += Vector3(cos(step * 0.5) * 0.008, sin(step) * 0.010, 0) * clampf(pace / 4.0, 0.0, 1.6)
	at += Vector3(-_sway.x, _sway.y, 0) + Vector3(0, 0.004 * sin(Time.get_ticks_msec() / 700.0), 0)
	turn += Vector3(_sway.y, -_sway.x, -_sway.x) * 0.9
	if pace > 6.0 and t > 0.8:  # Running: the tool comes down and across.
		turn += Vector3(-0.25, 0.30, 0.10)
		at += Vector3(-0.02, -0.05, 0.04)
	at.y -= 0.55 * (1.0 - smoothstep(0.0, 1.0, _drawn))
	_hand.position = _hand.position.lerp(at, 1.0 - exp(-40.0 * delta))
	_hand.rotation = _hand.rotation.lerp(turn, 1.0 - exp(-40.0 * delta))
	_hand.visible = not down and not is_zoomed()


func take_damage(amount: int) -> void:
	if down:
		return
	if Items.Kind.ARMOR in owned:  # Half gets through.
		_dents += amount
		@warning_ignore("integer_division")
		amount = _dents / 2
		_dents %= 2
	health = maxi(0, health - amount)
	_unhurt_time = 0.0
	Sounds.play("hit")
	if health == 0:
		_fall()


func _fall() -> void:
	down = true
	flying = false
	knocked_out.emit()
	velocity = Vector3.ZERO
	_obstacle.velocity = Vector3.ZERO
	_hand.visible = false
	var fall := create_tween().set_parallel()
	fall.tween_property(camera, "position:y", 0.35, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(camera, "rotation:z", 1.2, 0.4)
	fall.chain().tween_interval(OUT_TIME)
	fall.chain().tween_callback(_wake)


func _wake() -> void:
	global_position = home
	camera.position.y = _eye_height
	camera.rotation = Vector3.ZERO
	rotation.y = 0.0
	health = MAX_HEALTH
	_hand.visible = true
	down = false


func is_in_danger() -> bool:
	return get_tree().get_nodes_in_group(&"raiders").any(func(r) -> bool: return r.global_position.distance_to(global_position) < DANGER)


## Straight to one of your fires, with the people around you who follow you or are picked.
func travel(fire: Beacon, squad: Squad) -> bool:
	if down or not fire.is_lit() or is_in_danger():
		refused.emit("Raiders are too close" if is_in_danger() else "")
		return false
	var company: Array[Worker] = squad.workers.filter(func(w) -> bool:
		return (w.selected or w.order == Worker.Order.FOLLOW) and not w.perched and not w.station and w.global_position.distance_to(global_position) < COMPANY)
	var way := fire.global_position - global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 1.0 else Vector3.FORWARD
	global_position = world.walkable_point(fire.global_position - way * 6.0) + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_last_dry = global_position
	var spots := squad.spots_around(global_position, company.size(), 2.0)
	for i in company.size():
		company[i].bring_to(spots[i])
	traveled.emit()
	return true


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
