class_name Outpost
extends Beacon
## A cold fire out in the land. Light it and it sends supplies and houses one more
## person, plus something that depends on its biome. Raiders go for the nearest lit fire, so it also draws them.

const FIRE_HEALTH := 40
const LIGHT_COST := 15
const TRICKLE_TIME := 8.0
const TITLES: Array[String] = ["Farmstead", "Lumber camp", "Lookout", "Herb garden"]
const PERKS: Array[String] = ["2x supplies", "Cheap building", "Shows raids", "Fast healing"]
const BANNERS: Array[Color] = [
	Color(0.93, 0.80, 0.35), Color(0.35, 0.62, 0.35), Color(0.62, 0.72, 0.88), Color(0.62, 0.46, 0.72),
]

var biome := WorldPlan.Biome.PLAINS
var known := false                 ## You've seen it, so it's on your compass.

var _trickle := 0.0


func _init() -> void:
	cost = LIGHT_COST
	slots = 1
	built = false
	solid = true
	size = Vector3(2.4, 3.0, 2.4)
	full_health = FIRE_HEALTH
	health = FIRE_HEALTH


func _ready() -> void:
	title = TITLES[biome]
	super()


func take_damage(amount: int) -> void:
	super(amount)
	if health <= 0 and built:
		_go_dark()


## Back to a cold plot. Whoever was tending it is free again, and it can be relit.
func _go_dark() -> void:
	built = false
	_paid = false
	_progress = 0.0
	for w in crew.duplicate():
		w.hold()
	_rebuild_look()


func _finished() -> void:
	health = full_health
	_trickle = 0.0


func _build_status() -> String:
	return super() + "\n+1 person, " + PERKS[biome].to_lower()


func _status() -> String:
	return "\n" + PERKS[biome]


func _physics_process(delta: float) -> void:
	super(delta)
	if is_lit():
		_trickle += delta * (2.0 if biome == WorldPlan.Biome.PLAINS else 1.0) / TRICKLE_TIME
		if _trickle >= 1.0:
			_trickle -= 1.0
			site.earn(1)


## A tall banner, so you can spot it from high ground.
func _model(parent: Node3D) -> void:
	super(parent)
	if not built:
		parent.remove_child(_flame)
		_flame.queue_free()
		_flame = null
	var wood := Color(0.36, 0.28, 0.2)
	Shapes.cylinder(parent, 0.08, 0.12, 9.0, Vector3(1.6, 4.5, 0), wood)
	var banner := Shapes.box(parent, Vector3(1.7, 2.6, 0.08), Vector3(2.5, 7.4, 0), BANNERS[biome])
	banner.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
