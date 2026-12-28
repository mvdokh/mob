class_name Bomb
extends Node3D
## A bomb you threw, or a rocket. It goes off on whatever it hits first, and hurts raiders
## and red fires nearby. Your own people know to keep their heads down.

const RADIUS := 4.5
const FALL := 16.0
const TOUCH := 0.8                 ## This close to a raider counts as a hit.
const FIRE_DAMAGE := 8
const LONGEST := 6.0               ## Seconds before it goes off by itself.

var velocity := Vector3.ZERO
var damage := 10
var is_rocket := false
var _age := 0.0
var _puff_wait := 0.0


static func launch(parent: Node3D, from: Vector3, speed: Vector3, harm: int, rocket: bool) -> Bomb:
	var bomb := Bomb.new()
	bomb.velocity = speed
	bomb.damage = harm
	bomb.is_rocket = rocket
	parent.add_child(bomb)
	bomb.global_position = from
	if rocket:
		bomb.look_at(from + speed, Vector3.UP if absf(speed.normalized().y) < 0.98 else Vector3.RIGHT)
		Shapes.cylinder(bomb, 0.05, 0.05, 0.5, Vector3.ZERO, Color(0.30, 0.34, 0.26)).rotation.x = PI / 2.0
		Shapes.cylinder(bomb, 0.0, 0.07, 0.18, Vector3(0, 0, -0.33), Color(0.62, 0.16, 0.12)).rotation.x = -PI / 2.0
	else:
		Items.model(bomb, Items.Kind.BOMBS)
	return bomb


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_rocket:
		velocity.y -= FALL * delta
		rotate_object_local(Vector3.RIGHT, 9.0 * delta)
	_puff_wait -= delta
	if is_rocket and _puff_wait <= 0.0:
		_puff_wait = 0.03
		Shots.puff(get_parent(), global_position, 0.34, Color(0.80, 0.78, 0.76, 0.5))
	var next := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, World.LAYER | World.PROP_LAYER | Station.SOLID_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		_go_off(hit.position)
		return
	for raider: Raider in get_tree().get_nodes_in_group(&"raiders"):
		var nearest := Geometry3D.get_closest_point_to_segment(raider.aim_center(), global_position, next)
		if nearest.distance_to(raider.aim_center()) < TOUCH:
			_go_off(nearest)
			return
	global_position = next
	if _age > LONGEST:
		_go_off(next)


func _go_off(at: Vector3) -> void:
	for raider: Raider in get_tree().get_nodes_in_group(&"raiders"):
		var away := raider.aim_center().distance_to(at)
		if away < RADIUS:
			raider.provoke()
			raider.take_damage(roundi(damage * lerpf(1.0, 0.65, away / RADIUS)))
	var you: Player = get_tree().get_first_node_in_group(&"player")
	for fire: Outpost in you.site.fires:
		if fire.red and fire.global_position.distance_to(at) < RADIUS:
			fire.take_damage(FIRE_DAMAGE)
	Sounds.play("boom", at, 4.0, 22.0)
	Shots.blast(get_parent(), at, RADIUS)
	you.shake(clampf(1.4 - you.global_position.distance_to(at) / 24.0, 0.0, 1.0))
	queue_free()
