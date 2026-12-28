class_name Scout
extends Node
## Notices fires and old houses as you see them. Nearby ones always count. Farther ones need a clear
## line of sight, so high ground is worth climbing and forests hide things.


const NEAR := 40.0
const FAR := 190.0
const FOREST_FAR := 60.0
const HOUSE_FAR := 95.0
const INTERVAL := 0.25
const PATCH := 16.0                ## Meters per side of one patch of the map.
const SEEN_BY_YOU := 95.0
const SEEN_BY_PEOPLE := 45.0
const SEEN_BY_FIRE := 75.0

@export var camera: Camera3D
@export var site: Site
@export var world: World

var seen := PackedByteArray()      ## 255 for each patch of land someone has been near.
var _across := 0
var _clock := 0.0
var _turn := 0


func _ready() -> void:
	_across = ceili(world.plan.side * WorldPlan.CELL / PATCH)
	seen.resize(_across * _across)


func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = INTERVAL
	_look_around()
	for outpost in site.outposts:
		if not outpost.known and can_see(outpost):
			outpost.known = true
	for house in site.buildings:
		if not house.known:
			house.known = _is_house_in_view(house)


func _is_house_in_view(house: Building) -> bool:
	var top := house.mark_point() + Vector3.DOWN * 0.3  # Just above the roof, which would be in the way.
	var distance := camera.global_position.distance_to(top)
	return distance < NEAR or distance < HOUSE_FAR and camera.is_position_in_frustum(top) and _is_clear(top)


func can_see(outpost: Outpost) -> bool:
	var from := camera.global_position
	var banner := outpost.global_position + Vector3.UP * 7.5
	var distance := from.distance_to(banner)
	if distance < NEAR:
		return true
	var in_woods := world.biome_at(from) == WorldPlan.Biome.FOREST or world.biome_at(banner) == WorldPlan.Biome.FOREST
	if distance > (FOREST_FAR if in_woods else FAR) or not camera.is_position_in_frustum(banner):
		return false
	return _is_clear(banner)


func _is_clear(to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, to, World.LAYER | World.PROP_LAYER)
	return camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# --- The map ---

func _look_around() -> void:
	_uncover(camera.global_position, SEEN_BY_YOU)
	# The rest hardly changes, so they take turns.
	var others := get_tree().get_nodes_in_group(&"workers") + site.lit_outposts()
	for i in mini(8, others.size()):
		_turn = (_turn + 1) % others.size()
		_uncover(others[_turn].global_position, SEEN_BY_FIRE if others[_turn] is Outpost else SEEN_BY_PEOPLE)


func _uncover(at: Vector3, radius: float) -> void:
	var middle := (Vector2(at.x, at.z) - world.plan.origin) / PATCH - Vector2.ONE * 0.5
	var reach := radius / PATCH
	for z in range(maxi(0, ceili(middle.y - reach)), mini(_across, floori(middle.y + reach) + 1)):
		for x in range(maxi(0, ceili(middle.x - reach)), mini(_across, floori(middle.x + reach) + 1)):
			if Vector2(x, z).distance_squared_to(middle) < reach * reach:
				seen[z * _across + x] = 255


## What's been seen, for the map. White is seen, black isn't.
func picture() -> ImageTexture:
	return ImageTexture.create_from_image(_image())


func update(old: ImageTexture) -> void:
	old.update(_image())


func _image() -> Image:
	return Image.create_from_data(_across, _across, false, Image.FORMAT_R8, seen)
