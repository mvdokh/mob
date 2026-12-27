class_name Beacon
extends Station
## The heart of the site. If it goes out, you lose. People can tend it back to health.

signal went_out
signal damaged

const MAX_HEALTH := 200
const TEND_TIME := 0.8
const HIT_REACH := 3.4             ## How near you have to be to beat it out.
const SETTLER_COST := 10
const HOME_PERKS: Array[String] = ["Rich farms", "Cheap building", "Sharp spears", "Fast healing"]  ## By biome.
const FLAMES: Array[Color] = [Color(1.0, 0.42, 0.07), Color(1.0, 0.80, 0.35)]

var full_health := MAX_HEALTH
var health := MAX_HEALTH

var _tend := 0.0
var _flame: Node3D
var _light := OmniLight3D.new()
var _crackle := Sounds.crackle()
var _time := 0.0


func _ready() -> void:
	super()
	_light.omni_range = 14.0
	_light.position.y = 3.4
	_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_light.shadow_blur = 1.5
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 90.0
	_light.distance_fade_length = 30.0
	_light.distance_fade_shadow = 45.0
	add_child(_light)
	add_child(_crackle)


## Burning, and yours.
func is_lit() -> bool:
	return built and health > 0


## Burning, whoever it belongs to.
func is_burning() -> bool:
	return is_lit()


func _act() -> Puppet.Act:
	return Puppet.Act.TEND


func _flame_colors() -> Array[Color]:
	return FLAMES


func _status() -> String:
	return "\n" + HOME_PERKS[site.world.plan.home_biome()]


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(0, health - amount)
	Sounds.play("hit", global_position + Vector3.UP * 1.5, -3.0)
	damaged.emit()
	if health == 0:
		went_out.emit()


func _work(here: Array[Worker], delta: float) -> void:
	if health >= full_health:
		for w in here:
			w.dismiss()
		return
	_tend += delta * here.size() / TEND_TIME
	if _tend >= 1.0:
		_tend -= 1.0
		health += 1


func _spot(index: int) -> Vector3:
	return site.world.walkable_point(global_position + Vector3(-1.2 if index % 2 == 0 else 1.2, 0, 2.6))


func _process(delta: float) -> void:
	_time += delta
	_light.visible = is_burning()
	if _crackle.stream and _crackle.playing != is_burning():
		_crackle.playing = is_burning()
	if not _flame:
		return
	var strength := float(health) / full_health
	var flicker := 1.0 + 0.08 * sin(_time * 11.0) + 0.05 * sin(_time * 17.0)
	_flame.scale = Vector3.ONE * maxf(0.01, lerpf(0.3, 1.0, strength) * flicker) if health > 0 else Vector3.ONE * 0.01
	_light.light_energy = lerpf(2.2, 4.5, Weather.dark) * strength * flicker
	_light.omni_range = lerpf(14.0, 25.0, Weather.dark)
	_light.shadow_enabled = Weather.dark > 0.3  # People around the fire throw long shadows.


func _model(parent: Node3D) -> void:
	Shapes.cylinder(parent, 0.9, 1.2, 0.5, Vector3(0, 0.25, 0), Color(0.33, 0.33, 0.34))
	Shapes.cylinder(parent, 0.35, 0.5, 1.2, Vector3(0, 1.0, 0), Color(0.38, 0.38, 0.39))
	Shapes.cylinder(parent, 1.0, 0.45, 0.5, Vector3(0, 1.8, 0), Color(0.28, 0.28, 0.29))
	_flame = Node3D.new()
	_flame.position.y = 2.0
	parent.add_child(_flame)
	Shapes.fire(_flame, _flame_colors())
	var halo := QuadMesh.new()
	halo.size = Vector2(9.0, 9.0)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/halo.gdshader")
	glow.set_shader_parameter("color", _flame_colors()[0].lerp(_flame_colors()[1], 0.6))
	halo.material = glow
	var instance := MeshInstance3D.new()
	instance.mesh = halo
	instance.position.y = 1.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.add_child(instance)
	for i in 5:  # Logs, leaning into the middle.
		var turn := TAU * i / 5.0
		var log_part := Shapes.cylinder(parent, 0.07, 0.09, 1.1, Vector3(sin(turn) * 0.42, 2.12, cos(turn) * 0.42), Color(0.20, 0.14, 0.10))
		log_part.rotation = Vector3(-0.75, turn, 0)
	_light.light_color = _flame_colors()[0].lerp(Color.WHITE, 0.3)
