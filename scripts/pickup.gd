class_name Pickup
extends Node3D
## Something lying in a building that you can take.

const REACH := 3.0
const ANGLE := deg_to_rad(16.0)

var item := Items.Kind.SUPPLIES
var house: Building

var _ring: MeshInstance3D
var _time := randf() * 5.0


func _ready() -> void:
	add_to_group(&"pickups")
	var thing := Items.model(self, item)
	if Items.is_held(item):  # Lying on its side.
		thing.rotation = Vector3(0, PI / 2.0 - 0.3, PI / 2.0)
		thing.position = Vector3(-0.25, 0.05, 0)
		if item == Items.Kind.BOMBS:
			thing.rotation = Vector3.ZERO
			thing.position = Vector3(0, 0.06, 0)
	elif item == Items.Kind.SPYGLASS:
		thing.rotation.y = 0.8
		thing.position.y = 0.04
	Shapes.merge(thing)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.40
	torus.outer_radius = 0.44
	torus.rings = 32
	torus.ring_segments = 6
	_ring = Shapes.add(self, torus, Vector3(0, 0.02, 0), Shapes.material(Worker.ACCENT, true))
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta
	_ring.scale = Vector3.ONE * (1.0 + 0.10 * sin(_time * 3.0))


## Goes to you, or to everyone, depending on what it is.
func take(player: Player) -> void:
	if Items.is_for_you(item):
		player.collect(item)
	else:
		house.site.collect(item, player.global_position)
	Sounds.play("take", global_position)
	house.remove(item)


func label() -> String:
	return ("%s\n%s" % [Items.title(item), Items.use(item)]).strip_edges()
