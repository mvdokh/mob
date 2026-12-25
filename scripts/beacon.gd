class_name Beacon
extends Station
## The heart of the site. If it goes out, you lose. People can tend it back to health,
## and you can call settlers from it.

signal went_out
signal damaged

const MAX_HEALTH := 100
const TEND_TIME := 1.2
const SETTLER_COST := 15
const CALL_RANGE := 14.0
const HOME_PERKS: Array[String] = ["Rich farms", "Cheap building", "Shows raids", "Fast healing"]  ## By biome.

var full_health := MAX_HEALTH
var health := MAX_HEALTH

var _tend := 0.0
var _flame: Node3D
var _light := OmniLight3D.new()
var _time := 0.0


func _ready() -> void:
	super()
	_light.light_color = Color(1, 0.65, 0.3)
	_light.omni_range = 14.0
	_light.position.y = 3.0
	add_child(_light)


func is_lit() -> bool:
	return built and health > 0


func _status() -> String:
	return "\n" + HOME_PERKS[site.world.plan.home_biome()]


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(0, health - amount)
	damaged.emit()
	if health == 0:
		went_out.emit()


func _work(here: Array[Worker], delta: float) -> void:
	if health >= full_health:
		return
	_tend += delta * here.size() / TEND_TIME
	if _tend >= 1.0:
		_tend -= 1.0
		health += 1


func _spot(index: int) -> Vector3:
	return site.world.walkable_point(global_position + Vector3(-1.2 if index % 2 == 0 else 1.2, 0, 2.6))


func _process(delta: float) -> void:
	_time += delta
	_light.visible = is_lit()
	if not _flame:
		return
	var strength := float(health) / full_health
	var flicker := 1.0 + 0.08 * sin(_time * 11.0) + 0.05 * sin(_time * 17.0)
	_flame.scale = Vector3.ONE * maxf(0.01, lerpf(0.3, 1.0, strength) * flicker) if health > 0 else Vector3.ONE * 0.01
	_light.light_energy = 2.2 * strength * flicker


func _model(parent: Node3D) -> void:
	Shapes.cylinder(parent, 0.9, 1.2, 0.5, Vector3(0, 0.25, 0), Color(0.33, 0.33, 0.34))
	Shapes.cylinder(parent, 0.35, 0.5, 1.2, Vector3(0, 1.0, 0), Color(0.38, 0.38, 0.39))
	Shapes.cylinder(parent, 1.0, 0.45, 0.5, Vector3(0, 1.8, 0), Color(0.28, 0.28, 0.29))
	_flame = Node3D.new()
	_flame.position.y = 2.0
	parent.add_child(_flame)
	Shapes.cylinder(_flame, 0.0, 0.75, 2.0, Vector3(0, 1.0, 0), Color(1.0, 0.48, 0.12), true)
	Shapes.cylinder(_flame, 0.0, 0.42, 1.3, Vector3(0, 0.75, 0.25), Color(1.0, 0.82, 0.35), true)
