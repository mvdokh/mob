class_name Commander
extends Node
## Turns where you're looking into orders: who is under the crosshair, and which station
## or patch of ground you're pointing at.

signal refused(text: String)          ## Why an order couldn't be given.

const PICK_RANGE := 100.0
const PICK_ANGLE := deg_to_rad(2.5)   ## Aim assist: how far off a distant worker you can be.
const PICK_WIDTH := 0.5               ## Up close, you have to be about this near, in meters.
const ORDER_RANGE := 60.0
const MAX_UPWARD_AIM := deg_to_rad(12.0)
const WORLD_LAYER := World.LAYER | World.PROP_LAYER

@export var camera: Camera3D
@export var squad: Squad
@export var world: World
@export var site: Site
@export var marker: Node3D

var hovered: Worker
var aimed_raider: Raider
var aim_station: Station           ## The station you're pointing at, if any.
var aim_point := Vector3.ZERO
var aim_valid := false

@onready var player: Player = get_parent()


func _physics_process(_delta: float) -> void:
	_update_hovered()
	_update_aim()
	# Stations draw their own outline, so the marker is only for open ground.
	marker.visible = aim_valid and not aim_station and not aimed_raider and not squad.selection().is_empty()
	marker.global_position = aim_point
	# Thicken the beam with distance, so far-off spots stay visible.
	var thickness := maxf(1.0, camera.global_position.distance_to(aim_point) / 10.0)
	marker.get_node("Beam").scale = Vector3(thickness, 1, thickness)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("select_aimed"):
		if hovered and not player.raider_in_reach():
			squad.toggle(hovered)
		else:
			player.swing()
	elif event.is_action_pressed("select_all"):
		squad.toggle_mob()
	elif event.is_action_pressed("order_go"):
		if _has_selection():
			if aimed_raider:
				squad.order_attack(aimed_raider)
			elif aim_station:
				squad.order_station(aim_station)
			elif aim_valid:
				squad.order_go(aim_point)
	elif event.is_action_pressed("select_armed"):
		squad.select_armed()
	elif event.is_action_pressed("interact"):
		if can_call_settler():
			call_settler()
	elif event.is_action_pressed("order_follow"):
		if _has_selection():
			squad.order_follow()
	elif event.is_action_pressed("order_hold"):
		if _has_selection():
			squad.order_hold()
	else:
		for w in squad.workers:
			if event.is_action_pressed("select_%d" % w.number):
				squad.toggle(w)


## You have to be near the beacon and looking at it.
func can_call_settler() -> bool:
	return aim_station == site.beacon and camera.global_position.distance_to(site.beacon.global_position) < Beacon.CALL_RANGE


func call_settler() -> void:
	if squad.workers.size() >= site.room():
		refused.emit("No room")
	elif not site.spend(Beacon.SETTLER_COST):
		refused.emit("Need %d" % Beacon.SETTLER_COST)
	else:
		var toward_you := camera.global_position - site.beacon.global_position
		toward_you.y = 0
		var worker := squad.settle(site.beacon.global_position + toward_you.normalized() * 3.0)
		worker.face(camera.global_position)


func _has_selection() -> bool:
	if squad.selection().is_empty():
		refused.emit("Nobody selected")
		return false
	return true


func _update_hovered() -> void:
	aimed_raider = _pick(get_tree().get_nodes_in_group(&"raiders")) as Raider
	var best := _pick(squad.workers) as Worker
	if best != hovered:
		if hovered:
			hovered.hovered = false
		hovered = best
		if hovered:
			hovered.hovered = true


## Whoever is closest to the crosshair, with a little aim assist.
func _pick(units: Array) -> Unit:
	var best: Unit = null
	var best_angle := INF
	var from := camera.global_position
	var forward := -camera.global_basis.z
	for unit: Unit in units:
		var to := unit.global_position - from
		var distance := Vector2(to.x, to.z).length()
		if distance > PICK_RANGE:
			continue
		# Measure to the nearest part of the body, so heads and feet count too.
		var slope := forward.y / maxf(Vector2(forward.x, forward.z).length(), 0.001)
		to.y += clampf(slope * distance - to.y, 0.2, 1.6)
		var angle := forward.angle_to(to)
		var allowed := maxf(PICK_ANGLE, atan2(PICK_WIDTH, distance))
		if angle < allowed and angle < best_angle and _ray(from, unit.aim_center()).is_empty():
			best = unit
			best_angle = angle
	return best


## Finds the spot you're pointing at. Pointing at the horizon means "as far as they can
## hear me, that way", so orders don't fail just because you aimed slightly high.
func _update_aim() -> void:
	var from := camera.global_position
	var forward := -camera.global_basis.z
	_aim_at_station(null)
	aim_valid = asin(clampf(forward.y, -1, 1)) < MAX_UPWARD_AIM
	var hit := _ray(from, from + forward * ORDER_RANGE, WORLD_LAYER | Station.PICK_LAYER)
	if hit and hit.collider.get_parent() is Station:
		_aim_at_station(hit.collider.get_parent())
		aim_valid = true  # Looking up at a tower still counts.
		aim_point = aim_station.global_position
		return
	if not aim_valid:
		return
	var point: Vector3 = hit.position if hit else from + forward * ORDER_RANGE
	aim_point = world.walkable_point(point)


func _aim_at_station(station: Station) -> void:
	if aim_station:
		aim_station.highlighted = false
	aim_station = station
	if aim_station:
		aim_station.highlighted = true


func _ray(from: Vector3, to: Vector3, mask := WORLD_LAYER) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return camera.get_world_3d().direct_space_state.intersect_ray(query)
