class_name Puppet
extends Node3D
## A jointed body, animated in code: hips, knees, ankles, shoulders, elbows and a wrist.
## The unit says how fast it's moving and what it's doing, and this moves the limbs to match.

enum Act { NONE, HOE, HAMMER, CHOP, TEND, SIT, READY, SCARED, AIM, SEARCH, MINE, SHOOT, KNEEL, TALK, STRETCH, DANCE, WATCH, WARM }
enum Tool { NONE, HOE, AXE, HAMMER, SPEAR, BOW, CLUB, PICKAXE, RIFLE }

const THIGH := 0.43
const SHIN := 0.43
const ANKLE := 0.05                ## Height of the ankle above the sole.
const HIP := THIGH + SHIN + ANKLE
const UPPER_ARM := 0.27
const FOREARM := 0.25
const SHOULDER := Vector3(0.21, 0.47, 0.0)
const NEAR := 110.0                ## Farther away than this, nobody can see limbs move.
const HEARD := 16.0                ## Steps and work are only heard this close.
const STRIKE_TIME := 0.32
const FALL_TIME := 0.75
const BEARERS := 3                ## One in three carries a torch at night,
const RED_BEARERS := 2            ## and every other raider.
const SKINS: Array[Color] = [
	Color(0.87, 0.68, 0.56), Color(0.74, 0.54, 0.41), Color(0.55, 0.38, 0.28), Color(0.36, 0.25, 0.19),
]
const HAIRS: Array[Color] = [Color(0.10, 0.08, 0.07), Color(0.27, 0.17, 0.10), Color(0.55, 0.40, 0.21), Color(0.45, 0.43, 0.41)]
const WOOD := Color(0.42, 0.31, 0.20)
const METAL := Color(0.62, 0.65, 0.70)

const DETAIL := 42.0               ## Eyes, belts and the like are only drawn this close.
const EVERY_FRAME := 32.0         ## Farther away than this, limbs move every other frame,
const HALF := 64.0                ## and farther than this, every third.
const FLINCH_TIME := 0.34
const KNOCKS := {Act.HOE: "dig", Act.CHOP: "chop", Act.MINE: "mine", Act.HAMMER: "hammer", Act.TEND: "dig"}

static var animate := DisplayServer.get_name() != "headless"
static var _count := 0
static var _meshes := {}
static var _paints := {}

@export var raider := false

var speed := 0.0
var act := Act.NONE
var partner: Node3D                ## Who they're talking to.
var tool := Tool.NONE:
	set(value):
		if tool != value:
			tool = value
			_show_tool()
var carrying := false:
	set(value):
		if carrying != value:
			carrying = value
			_bundle.visible = value
## A round shield, carried on the back.
var shield := false:
	set(value):
		if value and not shield:
			_shield = _joint(_upper, Vector3(-0.02, 0.27, 0.19))
			_part(_shield, _cone(0.27, 0.27, 0.035), Vector3.ZERO, _paint(Color(0.26, 0.44, 0.66))).rotation.x = PI / 2.0 + 0.12
			_part(_shield, _cone(0.285, 0.285, 0.02), Vector3(0, 0, -0.012), _paint(METAL), false).rotation.x = PI / 2.0 + 0.12
			_part(_shield, _cone(0.05, 0.075, 0.05), Vector3(0, 0, 0.035), _paint(METAL), false).rotation.x = PI / 2.0 + 0.12
		elif shield and not value:
			_shield.queue_free()
		shield = value

var tunic := StandardMaterial3D.new()
var _shield: Node3D

var _time := randf() * 10.0
var _phase := randf() * TAU
var _pace := randf_range(0.9, 1.1)
var _is_near := true
var _is_heard := false
var _was_high := false             ## The tool was up a moment ago.
var _left_down := false
var _look_clock := 0.0
var _strike_left := 0.0
var _wave_left := 0.0
var _cheer_left := 0.0
var _glance := 0.0
var _faces_you := false            ## You're close by, so their head turns to you.
var _tools: Dictionary[int, Node3D] = {}
var _upper: Node3D
var _head: Node3D
var _hat: Node3D
var _helmet: Node3D
var _hair: Node3D
var _bundle: Node3D
var _legs: Array[Node3D] = []       ## Left and right, turning at the hip,
var _shins: Array[Node3D] = []      ## the knee,
var _feet: Array[Node3D] = []       ## and the ankle.
var _arms: Array[Node3D] = []       ## Turning at the shoulder,
var _forearms: Array[Node3D] = []   ## the elbow,
var _skirt: Node3D                  ## Falls over the thighs when sitting or kneeling.
var _wrist: Node3D                  ## and the right wrist, for tools.
var _torch: Torch                  ## Only for those who carry one.
var _fall := -1.0                   ## Seconds since falling down. Below zero while alive.
var _fall_side := 1.0
var _flinch_left := 0.0
var _dances := false               ## Celebrates by dancing instead of jumping.
var _rest := 1                     ## Moves its limbs once every so many frames.
var _frame := randi() % 6
var _saved_up := 0.0
var _last_speed := 0.0
var _surge := 0.0                  ## Leaning into a start, and back when stopping.
var _last_turn := 0.0
var _bank := 0.0


func _ready() -> void:
	tunic.roughness = 1.0
	tunic.emission_enabled = true
	tunic.emission_energy_multiplier = 0.0
	Shapes.add_weave(tunic)
	var skin := _paint(SKINS.pick_random(), true)
	var trousers := _paint(Color(0.13, 0.11, 0.11) if raider else [Color(0.25, 0.21, 0.18), Color(0.20, 0.21, 0.23), Color(0.31, 0.26, 0.19)].pick_random())
	var dark := _paint(Color(0.10, 0.08, 0.07))
	_upper = _joint(self, Vector3(0, HIP, 0))
	var chest := _part(_upper, _limb(0.195, 0.155, 0.40), Vector3(0, 0.46, 0), tunic)
	chest.scale = Vector3(1.0, 1.0, 0.68)
	_skirt = _joint(_upper, Vector3(0, 0.08, 0))
	var skirt := _part(_skirt, _cone(0.165, 0.262, 0.30), Vector3(0, -0.13, 0), tunic)
	skirt.scale = Vector3(0.95, 1.0, 0.95)
	var belt := _part(_upper, _cone(0.172, 0.178, 0.055), Vector3(0, 0.09, 0), dark, false)
	belt.scale = Vector3(1.0, 1.0, 0.76)
	_part(_upper, _cone(0.055, 0.065, 0.12), Vector3(0, 0.60, 0.01), skin, false)
	_head = _joint(_upper, Vector3(0, 0.66, 0))
	_part(_head, _ball(0.128), Vector3(0, 0.10, 0), skin).scale = Vector3(0.92, 1.18, 1.04)
	_part(_head, _ball(0.024), Vector3(0, 0.085, -0.135), skin, false).scale = Vector3(0.8, 1.3, 1.2)
	for side: float in [-1.0, 1.0]:
		_part(_head, _ball(0.015), Vector3(side * 0.047, 0.118, -0.117), dark, false)
		var leg := _joint(self, Vector3(side * 0.095, HIP, 0))
		_part(leg, _limb(0.088, 0.064, THIGH), Vector3.ZERO, trousers)
		var shin := _joint(leg, Vector3(0, -THIGH, 0))
		_part(shin, _limb(0.062, 0.046, SHIN), Vector3.ZERO, dark if raider else trousers)
		var foot := _joint(shin, Vector3(0, -SHIN, 0))
		var boot := _part(foot, _ball(0.062), Vector3(0, 0.005, -0.055), dark)
		boot.scale = Vector3(0.85, 0.9, 2.05)
		_legs.append(leg)
		_shins.append(shin)
		_feet.append(foot)
		var arm := _joint(_upper, SHOULDER * Vector3(side, 1, 1))
		_part(arm, _limb(0.068, 0.052, UPPER_ARM), Vector3.ZERO, tunic)
		var forearm := _joint(arm, Vector3(0, -UPPER_ARM, 0))
		_part(forearm, _limb(0.050, 0.037, FOREARM), Vector3.ZERO, skin)
		_part(forearm, _ball(0.048), Vector3(0, -FOREARM - 0.03, 0), skin, false).scale = Vector3(0.75, 1.2, 1.0)
		_arms.append(arm)
		_forearms.append(forearm)
	_wrist = _joint(_forearms[1], Vector3(0, -FOREARM - 0.03, 0))
	_add_headwear(dark)
	_add_tools()
	_show_tool()
	_count += 1
	if animate and _count % (RED_BEARERS if raider else BEARERS) == 0:
		_torch = Torch.held(_forearms[0], 8.0, 1.5)
		_torch.position = Vector3(0, -FOREARM - 0.03, 0)


# --- What units ask for ---

## Straw hats for people at work, helmets for people with spears.
func dress(hat: bool, helmet: bool) -> void:
	_hat.visible = hat and not helmet
	_helmet.visible = helmet
	if _hair:
		_hair.visible = not helmet


func strike() -> void:
	_strike_left = STRIKE_TIME


func wave() -> void:
	_wave_left = 0.7


func cheer(seconds: float) -> void:
	_cheer_left = seconds + randf() * 0.6
	_dances = randf() < 0.4
	if _dances:
		_cheer_left *= 2.0


## Hit by something: the head snaps back and the shoulders give.
func flinch() -> void:
	_flinch_left = FLINCH_TIME


## The knees give way, and the body drops to the ground.
func collapse() -> void:
	_fall = 0.0
	_fall_side = -1.0 if randf() < 0.5 else 1.0
	for kind in _tools:
		_tools[kind].visible = false
	if _torch:
		_torch.lit = false


# --- Movement ---

func _process(delta: float) -> void:
	if not animate:
		return
	if _fall >= 0.0:
		if _fall < FALL_TIME + 0.4:
			_pose_fall(delta)
		return
	_look_clock -= delta
	if _look_clock <= 0.0:
		_look_clock = randf_range(0.8, 2.8)
		_glance = randf_range(-0.8, 0.8)
		var camera := get_viewport().get_camera_3d()
		var distance := camera.global_position.distance_to(global_position) if camera else INF
		_is_near = distance < NEAR
		_rest = 1 if distance < EVERY_FRAME else 2 if distance < HALF else 3
		_faces_you = camera and distance < 7.0 and randf() < 0.75
		_is_heard = distance < HEARD
		if _torch:
			_torch.lit = Weather.dark > 0.45 and _has_free_hand()
	if not _is_near:
		return
	_saved_up += delta
	_frame += 1
	if _frame % _rest != 0:
		return
	delta = _saved_up
	_saved_up = 0.0
	_time += delta * _pace
	_flinch_left = maxf(0.0, _flinch_left - delta)
	_strike_left = maxf(0.0, _strike_left - delta)
	_wave_left -= delta
	_cheer_left -= delta

	# Angles for the left and right side. Positive swings a limb forward, bends an elbow,
	# or folds a knee.
	var leg := Vector2(0.03, -0.03)
	var knee := Vector2(0.06, 0.06)
	var arm := Vector2(0.06, 0.06)
	var elbow := Vector2(0.22, 0.22)
	var wrist := 0.0
	var spread := 0.09
	var breath := sin(_time * 1.7)
	var lean := 0.012 * breath
	var roll := 0.0
	var twist := 0.0
	var nod := 0.0
	var hop := 0.0
	var seat := -1.0               # Height of the hips when sitting.
	var sway := 0.0                # Hips to one side.
	var glance := _glance
	var moving := speed > 0.3
	if _faces_you and _strike_left <= 0.0:
		glance = clampf(_angle_to(get_viewport().get_camera_3d()), -1.15, 1.15)
	if moving:
		var reach := clampf(0.20 + speed * 0.085, 0.0, 0.64)
		var run := smoothstep(2.6, 4.4, speed)
		_phase += delta * speed * PI / (2.0 * HIP * sin(reach))  # Feet don't slide.
		var swing := sin(_phase) * reach
		leg = Vector2(swing, -swing) + Vector2.ONE * 0.10 * run
		# A knee folds while its leg comes forward, and is nearly straight under the weight.
		var fold := 0.55 + 0.75 * run
		knee = Vector2(maxf(0.0, cos(_phase + 0.4)), maxf(0.0, -cos(_phase + 0.4))) * fold + Vector2.ONE * (0.10 + 0.12 * run)
		arm = Vector2(-swing, swing) * lerpf(0.75, 1.15, run)
		elbow = Vector2(maxf(0.0, -sin(_phase)), maxf(0.0, sin(_phase))) * 0.35 + Vector2.ONE * lerpf(0.25, 1.15, run)
		lean = -0.03 - 0.035 * speed
		twist = swing * lerpf(0.16, 0.30, run)
		roll = 0.035 * cos(_phase)
		hop = 0.05 * run * absf(cos(_phase))
		if (cos(_phase) < 0.0) != _left_down:
			_left_down = not _left_down
			if _is_heard:
				Sounds.play("step", global_position, -10.0, 3.0)
		glance *= 0.25 if not _faces_you else 0.7

	match act:
		Act.SCARED:
			arm = Vector2(2.35 + 0.2 * sin(_time * 15.0), 2.35 + 0.2 * cos(_time * 13.0))
			elbow = Vector2(0.9, 0.9)
			spread = 0.35
			lean -= 0.12
		Act.READY:
			arm = Vector2(0.75, 0.35)
			elbow = Vector2(0.85, 1.25)
			spread = 0.02
			lean -= 0.12
			glance = 0.0
			if tool == Tool.RIFLE:
				arm = Vector2(0.95, 0.40)
				elbow = Vector2(0.80, 1.45)
				spread = -0.14
			if not moving:
				var shift := 0.05 * sin(_time * 2.6)
				leg = Vector2(0.55 + shift, -0.22 + shift)
				knee = Vector2(0.60, 0.42)
				twist = -0.25
		Act.SHOOT:
			arm = Vector2(1.38, 0.95)
			elbow = Vector2(0.28, 1.70)
			spread = -0.20
			lean = -0.10
			twist = -0.32
			glance = 0.0
			nod = -0.10
			leg = Vector2(0.38, -0.30)
			knee = Vector2(0.42, 0.18)
		_:
			if not moving:
				match act:
					Act.MINE:
						var lift := _lift(0.60)
						arm = Vector2(lerpf(0.95, 2.45, lift), lerpf(0.90, 2.60, lift))
						elbow = Vector2(lerpf(0.25, 0.85, lift), lerpf(0.20, 1.00, lift))
						wrist = lerpf(-1.05, -0.15, lift)
						lean = lerpf(-0.62, 0.14, lift)
						twist = lerpf(0.10, -0.25, lift)
						spread = -0.15
						leg = Vector2(lerpf(0.60, 0.35, lift), -0.22)
						knee = Vector2(lerpf(0.80, 0.35, lift), 0.25)
						glance = 0.0
					Act.KNEEL:
						var rub := sin(_time * 9.0)
						leg = Vector2(1.50, -0.12)
						knee = Vector2(1.52, 1.62)
						arm = Vector2(0.95 + 0.10 * rub, 0.95 - 0.10 * rub)
						elbow = Vector2(0.45 - 0.12 * rub, 0.45 + 0.12 * rub)
						spread = -0.10
						lean = -0.48 + 0.02 * breath
						nod = -0.12
						glance = 0.0
						seat = 0.50
					Act.SEARCH:
						var turn := sin(_time * 0.9)
						var busy := sin(_time * 5.0)
						arm = Vector2(1.05 + 0.28 * busy, 1.05 - 0.28 * busy)
						elbow = Vector2(0.55 - 0.35 * busy, 0.55 + 0.35 * busy)
						twist = 0.42 * turn
						lean = -0.46 - 0.10 * cos(_time * 0.7)
						leg = Vector2(0.45, 0.10)
						knee = Vector2(0.62, 0.42)
						nod = -0.20
						glance = 0.35 * turn
					Act.TALK:
						var speaks := sin(_time * 0.55 + (PI if raider else 0.0) + _phase) > 0.0  # They take turns.
						var beat := sin(_time * 4.2) * sin(_time * 1.3)
						if speaks:
							arm = Vector2(0.55 + 0.30 * beat, 0.62 - 0.26 * beat)
							elbow = Vector2(1.25 + 0.35 * beat, 1.15 - 0.40 * beat)
							spread = 0.14
							nod = 0.05 * sin(_time * 6.0)
						else:
							arm = Vector2(0.42, 0.40)  # Listening, arms folded.
							elbow = Vector2(1.72, 1.66)
							spread = -0.34
							nod = 0.07 * maxf(0.0, sin(_time * 3.1))
						sway = 0.025 * sin(_time * 0.8)
						glance = clampf(_angle_to(partner), -1.0, 1.0) if partner else 0.0
					Act.STRETCH:
						var t := fposmod(_time * 0.16, 1.0)
						var up := smoothstep(0.05, 0.22, t) * (1.0 - smoothstep(0.42, 0.56, t))
						var side := smoothstep(0.60, 0.68, t) * (1.0 - smoothstep(0.90, 0.98, t))
						arm = Vector2.ONE * (0.06 + 2.95 * up) + Vector2(0.25, 0.25) * side
						elbow = Vector2.ONE * (0.22 + 0.25 * up) + Vector2.ONE * 1.5 * side
						spread = 0.09 + 0.10 * up + 0.55 * side  # Then hands on hips, leaning over.
						lean += 0.16 * up
						roll = 0.22 * side * sin((t - 0.60) / 0.38 * TAU)
						nod = 0.25 * up
						hop = 0.03 * up
					Act.WATCH:
						var sweep := sin(_time * 0.42)
						arm.x = 1.62
						elbow.x = 2.15
						spread = 0.16
						twist = 0.30 * sweep
						glance = 0.65 * sweep
						lean = -0.05
						leg = Vector2(0.16, -0.10)
					Act.WARM:
						var rub := sin(_time * 7.0) * maxf(0.0, sin(_time * 0.8))
						arm = Vector2(0.98 + 0.10 * rub, 0.98 - 0.10 * rub)
						elbow = Vector2(0.62, 0.62)
						spread = -0.12 * float(rub != 0.0)
						lean = -0.12
						knee = Vector2(0.16, 0.10)
						sway = 0.02 * sin(_time * 0.9)
					Act.HOE:
						var lift := _lift(0.62)
						arm = Vector2.ONE * lerpf(0.55, 1.95, lift)
						elbow = Vector2.ONE * lerpf(0.30, 0.95, lift)
						wrist = lerpf(-1.25, -0.55, lift)
						lean = lerpf(-0.52, 0.06, lift)
						spread = -0.16
						leg = Vector2(0.48, -0.20)
						knee = Vector2(lerpf(0.62, 0.35, lift), 0.22)
						nod = -0.22
						glance = 0.0
					Act.CHOP:
						var lift := _lift(0.72)
						arm = Vector2(lerpf(1.10, 1.75, lift), lerpf(1.00, 2.05, lift))
						elbow = Vector2(lerpf(0.25, 0.9, lift), lerpf(0.20, 1.25, lift))
						wrist = lerpf(-1.0, -0.2, lift)
						twist = lerpf(0.55, -0.60, lift)
						lean = lerpf(-0.30, 0.02, lift)
						spread = -0.12
						leg = Vector2(0.45, -0.28)
						knee = Vector2(0.55, 0.30)
						glance = 0.0
					Act.HAMMER:
						var lift := _lift(1.7)
						arm = Vector2(0.75, lerpf(0.70, 1.35, lift))
						elbow = Vector2(0.75, lerpf(0.55, 1.45, lift))
						wrist = lerpf(-0.95, -0.35, lift)
						lean = lerpf(-0.42, -0.30, lift)
						leg = Vector2(0.50, -0.15)
						knee = Vector2(0.65, 0.35)
						nod = -0.2
						glance = 0.0
					Act.TEND:
						var lift := _lift(0.5)
						arm = Vector2.ONE * lerpf(0.40, 1.45, lift)
						elbow = Vector2.ONE * lerpf(0.25, 0.55, lift)
						lean = lerpf(-0.78, -0.10, lift)
						leg = Vector2.ONE * lerpf(0.75, 0.10, lift)
						knee = Vector2.ONE * lerpf(1.05, 0.15, lift)
						glance = 0.0
					Act.SIT:
						seat = 0.17
						leg = Vector2(2.05, 1.92)
						knee = Vector2(2.20, 1.98)
						arm = Vector2(0.95, 0.90) + Vector2.ONE * 0.03 * breath
						elbow = Vector2(0.55, 0.60)
						lean = -0.16 + 0.015 * breath
						spread = 0.02
					Act.AIM:
						arm = Vector2(1.52, 1.35)
						elbow = Vector2(0.04, 1.95)
						twist = 0.55
						glance = -0.50
						leg = Vector2(0.18, -0.18)
	if _torch and _torch.lit:
		_torch.lit = _has_free_hand()
		arm.x = 1.10 + 0.05 * sin(_phase) * float(moving)
		elbow.x = 1.05
		spread = 0.20
	if carrying:
		arm.y = 1.75
		elbow.y = 1.95
		lean -= 0.10
	if tool == Tool.RIFLE and act not in [Act.READY, Act.SHOOT] and _wave_left <= 0.0 and _cheer_left <= 0.0:
		arm = Vector2(0.62, 0.30) + Vector2(0.06, 0.06) * sin(_phase) * float(moving)  # Across the chest.
		elbow = Vector2(1.30, 1.50)
		spread = -0.18
	if tool == Tool.SPEAR and act != Act.READY and seat < 0.0:
		arm.y = 0.35 + 0.05 * sin(_phase) * float(moving)  # Holding it upright, even on the move.
		elbow.y = 0.95
	if _wave_left > 0.0:
		arm.x = 2.6
		elbow.x = 0.45 + 0.45 * sin(_time * 13.0)
		spread = 0.25
	if _cheer_left > 0.0 and _dances and not moving:
		var beat := _time * 7.0
		arm = Vector2(1.4 + 0.9 * sin(beat), 1.4 - 0.9 * sin(beat))
		elbow = Vector2.ONE * (1.1 + 0.4 * cos(beat * 2.0))
		spread = 0.45
		twist = 0.45 * sin(beat * 0.5)
		sway = 0.07 * sin(beat * 0.5)
		roll = -0.12 * sin(beat * 0.5)
		hop = 0.07 * absf(sin(beat))
		leg = Vector2(maxf(0.0, sin(beat * 0.5)), maxf(0.0, -sin(beat * 0.5))) * 0.9
		knee = leg * 1.5 + Vector2.ONE * 0.12
	elif _cheer_left > 0.0:
		var pump := absf(sin(_time * 6.0))
		arm = Vector2.ONE * (2.35 + 0.35 * pump)
		elbow = Vector2.ONE * (0.75 - 0.6 * pump)
		spread = 0.25
		if not moving:
			hop = 0.20 * pump
			knee = Vector2.ONE * 0.5 * (1.0 - pump)
			leg = knee * 0.5
	var hit := sin(PI * _strike_left / STRIKE_TIME)
	if hit > 0.0 and act == Act.SHOOT:
		lean += 0.12 * hit
		twist -= 0.10 * hit
		arm -= Vector2(0.10, 0.16) * hit
	elif hit > 0.0:
		if raider:
			var raised := _strike_left > STRIKE_TIME * 0.55
			arm.y = 2.7 if raised else 0.9
			elbow.y = 1.1 if raised else 0.1
			wrist = -0.2 if raised else -0.9
			twist = -0.4 if raised else 0.45
		else:
			arm += Vector2(0.30, 0.85) * hit
			elbow = elbow.lerp(Vector2(0.35, 0.20), hit)
			twist += 0.45 * hit
		lean -= 0.28 * hit
		leg += Vector2(0.18, -0.12) * hit

	var flinch := _flinch_left / FLINCH_TIME
	if flinch > 0.0:
		var give := sin(PI * minf(1.0, flinch * 1.15)) * flinch
		lean += 0.42 * give
		nod += 0.45 * give
		twist += 0.35 * give * _fall_side
		knee += Vector2.ONE * 0.35 * give
		leg += Vector2.ONE * 0.10 * give
		arm += Vector2(0.45, 0.25) * give
		spread += 0.25 * give

	# Leaning into starts and turns.
	_surge = lerpf(_surge, clampf((speed - _last_speed) / maxf(delta, 0.001) * 0.012, -0.16, 0.16), 1.0 - exp(-delta * 7.0))
	_last_speed = speed
	lean -= _surge
	var turned := angle_difference(_last_turn, rotation.y) / maxf(delta, 0.001)
	_last_turn = rotation.y
	_bank = lerpf(_bank, clampf(turned * speed * 0.012, -0.16, 0.16), 1.0 - exp(-delta * 6.0))

	var blend := 1.0 - exp(-delta * (34.0 if hit > 0.0 else 16.0))
	for i in 2:
		_turn(_legs[i], leg[i], blend)
		_turn(_shins[i], -knee[i], blend)
		_turn(_arms[i], arm[i], blend)
		_turn(_forearms[i], elbow[i], blend)
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, spread * (2 * i - 1), blend)
		# The sole stays flat while it carries weight, and points down as the leg swings.
		_turn(_feet[i], -(leg[i] - knee[i]) * (0.35 if moving and knee[i] > 0.45 else 0.95), blend)
	_turn(_wrist, wrist, blend)
	_turn(_skirt, 1.35 if act == Act.SIT and seat > 0.0 else clampf((leg.x + leg.y) * 0.4 - lean * 0.5, -0.1, 0.8), blend)
	_turn(_upper, lean, blend)
	_upper.rotation.y = lerpf(_upper.rotation.y, twist, blend)
	_upper.rotation.z = lerpf(_upper.rotation.z, roll + _bank, blend)
	var height := lerpf(_upper.position.y, seat, blend) if seat > 0.0 else lerpf(_upper.position.y, _standing_height() + hop, 1.0 - exp(-delta * 30.0))
	_upper.position.y = height
	_upper.position.x = lerpf(_upper.position.x, sway + (0.022 * cos(_phase) if moving else 0.0), blend)
	for i in 2:
		_legs[i].position.y = height
		_legs[i].position.x = 0.095 * (2 * i - 1) + _upper.position.x * 0.6
	_head.rotation.y = lerpf(_head.rotation.y, glance - twist * 0.6, 1.0 - exp(-delta * 5.0))
	_head.rotation.x = lerpf(_head.rotation.x, nod - lean * 0.7, blend)
	_pose_spear(hit, blend)
	_pose_rifle(hit, blend)
	if _torch and _torch.lit:
		_torch.global_basis = global_basis * Basis(Vector3.RIGHT, -0.12)  # Upright, whatever the arm does.


## The left hand can hold a torch.
func _has_free_hand() -> bool:
	return act in [Act.NONE, Act.READY, Act.STRETCH, Act.WATCH, Act.TALK, Act.WARM] and tool in [Tool.NONE, Tool.SPEAR, Tool.CLUB]


## How far the head has to turn to look at something.
func _angle_to(thing: Node3D) -> float:
	if not is_instance_valid(thing):
		return 0.0
	var to := global_basis.inverse() * (thing.global_position - global_position)
	var angle := atan2(-to.x, -to.z)
	return angle if absf(angle) < 1.9 else 0.0


func _turn(joint: Node3D, angle: float, blend: float) -> void:
	joint.rotation.x = lerpf(joint.rotation.x, angle, blend)


## The hips are as high as the straighter leg can hold them, so a foot is always down.
func _standing_height() -> float:
	var best := 0.0
	for i in 2:
		var thigh := _legs[i].rotation.x
		best = maxf(best, THIGH * cos(thigh) + SHIN * cos(thigh + _shins[i].rotation.x))
	return best + ANKLE


func _pose_fall(delta: float) -> void:
	_fall += delta
	var t := clampf(_fall / FALL_TIME, 0.0, 1.0)
	var buckle := sin(PI * minf(t * 1.25, 1.0))
	var down := smoothstep(0.25, 1.0, t)
	var blend := 1.0 - exp(-delta * 14.0)
	for i in 2:
		_turn(_legs[i], buckle * 0.8 + down * (0.35 if i == 0 else 0.05), blend)
		_turn(_shins[i], -buckle * 1.7 - down * (0.75 if i == 0 else 0.25), blend)
		_turn(_arms[i], lerpf(0.4, 1.2 + i * 0.7, down), blend)
		_turn(_forearms[i], lerpf(0.9, 0.3, down), blend)
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, 0.7 * (2 * i - 1) * down, blend)
	_turn(_upper, -0.35 * buckle, blend)
	_upper.rotation.z = lerpf(_upper.rotation.z, 0.0, blend)
	_head.rotation.y = lerpf(_head.rotation.y, 0.6 * _fall_side, blend)
	var height := lerpf(_standing_height(), HIP, down)
	_upper.position.y = height
	for l in _legs:
		l.position.y = height
	rotation.x = PI / 2.0 * down * down
	rotation.z = 0.35 * _fall_side * down
	position.y = 0.13 * down


## Raise slowly, bring down fast: 1 at the top of a swing, 0 at the bottom.
func _lift(per_second: float) -> float:
	var t := fposmod(_time * per_second, 1.0)
	var lift := smoothstep(0.0, 0.62, t) - smoothstep(0.70, 0.84, t)
	if _was_high and lift < 0.05 and _is_heard and KNOCKS.has(act):
		Sounds.play(KNOCKS[act], global_position + Vector3.UP * 0.6, -4.0, 5.0)
	_was_high = lift > 0.5 or (_was_high and lift >= 0.05)
	return lift


## Upright at rest, level when there's someone to fight, and forward on a hit.
func _pose_spear(hit: float, blend: float) -> void:
	if tool != Tool.SPEAR:
		return
	var spear := _tools[Tool.SPEAR]
	var level := act == Act.READY or hit > 0.0
	var sitting := act == Act.SIT and speed <= 0.3
	spear.rotation.x = lerpf(spear.rotation.x, -1.46 if level else -1.35 if sitting else -0.08 - _upper.rotation.x, blend)
	var goal := Vector3(0.17, 0.25, -0.42 - 0.70 * hit) if level else Vector3(0.42, -0.02, -0.3) if sitting else Vector3(0.25, 0.20, -0.33)
	spear.position = spear.position.lerp(goal, blend)


## Against the shoulder when aiming, forward when someone is close, across the chest otherwise.
func _pose_rifle(hit: float, blend: float) -> void:
	if tool != Tool.RIFLE:
		return
	var rifle := _tools[Tool.RIFLE]
	var at := Vector3(0.02, 0.24, -0.27)
	var turn := Vector3(0.55, 1.15, 0.0)
	if act == Act.SHOOT:
		at = Vector3(0.12, 0.50, -0.30 + 0.07 * hit)
		turn = Vector3(-_upper.rotation.x + 0.10 * hit, -_upper.rotation.y, 0.0)
	elif act == Act.READY or hit > 0.0:
		at = Vector3(0.12, 0.26, -0.34 - 0.55 * hit)
		turn = Vector3(0.05 - _upper.rotation.x, 0.0, 0.0)
	rifle.position = rifle.position.lerp(at, blend)
	rifle.rotation = rifle.rotation.lerp(turn, blend)


# --- Building the body ---

func _add_headwear(dark: Material) -> void:
	var hair := _paint(HAIRS.pick_random())
	_hair = _joint(_head, Vector3.ZERO)
	_part(_hair, _ball(0.128), Vector3(0, 0.132, 0.022), hair).scale = Vector3(1.0, 1.12, 1.06)
	if randf() < 0.4:
		_part(_head, _ball(0.075), Vector3(0, 0.015, -0.078), hair, false).scale = Vector3(1.05, 1.0, 0.8)
	_hat = _joint(_head, Vector3(0, 0.205, 0.01))
	var straw := _paint(Color(0.72, 0.58, 0.32))
	_part(_hat, _cone(0.27, 0.285, 0.022), Vector3.ZERO, straw)
	_part(_hat, _cone(0.085, 0.135, 0.12), Vector3(0, 0.06, 0), straw)
	_helmet = _joint(_head, Vector3(0, 0.13, 0.008))
	var steel := _paint(Color(0.16, 0.14, 0.14) if raider else METAL.darkened(0.25))
	_part(_helmet, _dome(0.152), Vector3(0, -0.01, 0), steel).scale = Vector3(1.0, 1.15, 1.08)
	_part(_helmet, _cone(0.158, 0.172, 0.03), Vector3(0, 0.0, 0), steel).scale = Vector3(1.0, 1.0, 1.08)
	_part(_helmet, _box(Vector3(0.022, 0.10, 0.015)), Vector3(0, -0.045, -0.163), steel, false)
	if raider:
		var horn := _paint(Color(0.62, 0.56, 0.45))
		for side: float in [-1.0, 1.0]:
			var low := _part(_helmet, _cone(0.022, 0.034, 0.12), Vector3(side * 0.185, 0.075, 0), horn)
			low.rotation.z = side * -1.05
			var high := _part(_helmet, _cone(0.0, 0.022, 0.15), Vector3(side * 0.262, 0.165, 0), horn)
			high.rotation.z = side * -0.25
	dress(false, raider)
	_bundle = _joint(_upper, Vector3(0.20, 0.60, 0.02))
	var wood := _paint(Color(0.38, 0.27, 0.18))
	for at: Vector3 in [Vector3(0, 0, 0), Vector3(0.10, 0.02, 0.03), Vector3(0.05, 0.09, -0.02)]:
		_part(_bundle, _cone(0.045, 0.055, 1.15), at, wood).rotation = Vector3(PI / 2.0, at.x * 0.6, 0)
	_bundle.visible = false


## Tools point forward from the hand when the arm hangs down, so they end up over the
## shoulder when it's raised. The spear moves on its own.
func _add_tools() -> void:
	var wood := _paint(WOOD)
	var metal := _paint(METAL)
	var made := func(kind: Tool, length: float, thick: float, paint: Material) -> Node3D:
		var tool_node := _joint(_wrist, Vector3.ZERO)
		var handle := _part(tool_node, _cone(thick, thick, length), Vector3(0, 0, 0.14 - length / 2.0), paint)
		handle.rotation.x = PI / 2.0
		_tools[kind] = tool_node
		return tool_node
	if raider:
		var black := _paint(Color(0.20, 0.15, 0.12))
		var club: Node3D = made.call(Tool.CLUB, 0.75, 0.026, black)
		var end := _part(club, _cone(0.065, 0.035, 0.34), Vector3(0, 0, -0.52), black)
		end.rotation.x = -PI / 2.0
		for turn in 4:
			var spike := _part(club, _cone(0.0, 0.014, 0.07), Vector3(cos(turn * PI / 2.0) * 0.075, sin(turn * PI / 2.0) * 0.075, -0.58), metal, false)
			spike.rotation.z = turn * PI / 2.0 - PI / 2.0
		return
	_part(made.call(Tool.HOE, 1.25, 0.018, wood), _box(Vector3(0.17, 0.17, 0.018)), Vector3(0, -0.085, -1.10), metal)
	var axe: Node3D = made.call(Tool.AXE, 0.78, 0.018, wood)
	_part(axe, _box(Vector3(0.028, 0.15, 0.09)), Vector3(0, -0.055, -0.59), metal)
	_part(axe, _box(Vector3(0.012, 0.05, 0.14)), Vector3(0, -0.140, -0.59), metal)
	_part(made.call(Tool.HAMMER, 0.42, 0.016, wood), _box(Vector3(0.055, 0.14, 0.06)), Vector3(0, -0.01, -0.27), metal)
	var bow := _joint(_forearms[0], Vector3(0, -FOREARM - 0.03, 0))
	for side: float in [-1.0, 1.0]:
		var half := _part(bow, _cone(0.008, 0.016, 0.56), Vector3(0, 0.045, side * 0.26), wood)
		half.rotation.x = side * (PI / 2.0 - 0.30)
	_tools[Tool.BOW] = bow
	var spear := _joint(_upper, Vector3(0.25, 0.20, -0.33))
	_part(spear, _cone(0.016, 0.018, 2.1), Vector3.ZERO, wood)
	_part(spear, _cone(0.0, 0.042, 0.24), Vector3(0, 1.15, 0), metal).scale = Vector3(1, 1, 0.4)
	_part(spear, _cone(0.026, 0.022, 0.07), Vector3(0, 1.02, 0), metal, false)
	_tools[Tool.SPEAR] = spear
	var pick: Node3D = made.call(Tool.PICKAXE, 0.86, 0.018, wood)
	for side: float in [-1.0, 1.0]:
		var spike := _part(pick, _cone(0.006, 0.026, 0.30), Vector3(0, side * 0.145, -0.63 + 0.03), metal)
		spike.rotation.x = side * 0.22 + (PI if side < 0.0 else 0.0)
	var rifle := _joint(_upper, Vector3(0.02, 0.24, -0.27))
	var barrel := _part(rifle, _cone(0.011, 0.014, 0.74), Vector3(0, 0.035, -0.42), _paint(Color(0.17, 0.17, 0.19)))
	barrel.rotation.x = -PI / 2.0
	_part(rifle, _box(Vector3(0.036, 0.05, 0.62)), Vector3(0, 0.005, -0.18), wood)
	_part(rifle, _box(Vector3(0.036, 0.11, 0.24)), Vector3(0, -0.045, 0.21), wood).rotation.x = 0.16
	_part(rifle, _box(Vector3(0.028, 0.04, 0.16)), Vector3(0, 0.04, 0.02), metal, false)
	_tools[Tool.RIFLE] = rifle


func _show_tool() -> void:
	for kind in _tools:
		_tools[kind].visible = kind == tool


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _part(parent: Node3D, mesh: Mesh, at: Vector3, paint: Material, shadow := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	if not shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = DETAIL
	parent.add_child(part)
	return part


# Everyone shares the same few meshes and paints, so a big crowd stays cheap to draw.

static func _paint(color: Color, smooth := false) -> Material:
	if not _paints.has(color):
		var paint := Shapes.material(color, false, false)
		if not smooth:
			Shapes.add_weave(paint)
		_paints[color] = paint
	return _paints[color]


static func _box(size: Vector3) -> Mesh:
	if not _meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_meshes[size] = mesh
	return _meshes[size]


static func _ball(radius: float) -> Mesh:
	if not _meshes.has(radius):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 14
		mesh.rings = 7
		_meshes[radius] = mesh
	return _meshes[radius]


static func _cone(top: float, bottom: float, height: float) -> Mesh:
	var key := [top, bottom, height]
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = height
		mesh.radial_segments = 12
		mesh.rings = 1
		_meshes[key] = mesh
	return _meshes[key]


static func _dome(radius: float) -> Mesh:
	var key := ["dome", radius]
	if not _meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius
		mesh.is_hemisphere = true
		mesh.radial_segments = 14
		mesh.rings = 5
		_meshes[key] = mesh
	return _meshes[key]


## A rounded, tapering piece that hangs down from its joint.
static func _limb(top: float, bottom: float, length: float) -> Mesh:
	var key := ["limb", top, bottom, length]
	if not _meshes.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.append_from(_cone(top, bottom, length), 0, Transform3D(Basis.IDENTITY, Vector3(0, -length / 2.0, 0)))
		surface.append_from(_ball(top), 0, Transform3D.IDENTITY)
		surface.append_from(_ball(bottom), 0, Transform3D(Basis.IDENTITY, Vector3(0, -length, 0)))
		_meshes[key] = surface.commit()
	return _meshes[key]
