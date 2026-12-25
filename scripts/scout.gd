class_name Scout
extends Node
## Notices outposts as you see them. Nearby ones always count. Farther ones need a clear
## line of sight, so high ground is worth climbing and forests hide things.

signal found(outpost: Outpost)

const NEAR := 40.0
const FAR := 190.0
const FOREST_FAR := 60.0
const INTERVAL := 0.25

@export var camera: Camera3D
@export var site: Site
@export var world: World

var _clock := 0.0


func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = INTERVAL
	for outpost in site.outposts:
		if not outpost.known and can_see(outpost):
			outpost.known = true
			found.emit(outpost)


func can_see(outpost: Outpost) -> bool:
	var from := camera.global_position
	var banner := outpost.global_position + Vector3.UP * 7.5
	var distance := from.distance_to(banner)
	if distance < NEAR:
		return true
	var in_woods := world.biome_at(from) == WorldPlan.Biome.FOREST or world.biome_at(banner) == WorldPlan.Biome.FOREST
	if distance > (FOREST_FAR if in_woods else FAR) or not camera.is_position_in_frustum(banner):
		return false
	var query := PhysicsRayQueryParameters3D.create(from, banner, World.LAYER | World.PROP_LAYER)
	return camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
