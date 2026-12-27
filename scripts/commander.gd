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
const FIRE_RANGE := 220.0
const FIRE_ANGLE := deg_to_rad(3.0)   ## How far off a distant fire's marker you can be.
const MARKER_ANGLE := deg_to_rad(1.6) ## This close to the guide's marker, it wins over whatever is in front.
const ORDER_COLOR := Color(0.35, 0.90, 0.85)

@export var camera: Camera3D
@export var squad: Squad
@export var world: World
@export var site: Site
@export var marker: Node3D
@export var guide: Guide

var hovered: Worker
var aimed_raider: Raider
var aimed_pickup: Pickup           ## Something in a building that you could take.
var aim_station: Station           ## The station you're pointing at, if any.
var aim_point := Vector3.ZERO
var aim_valid := false

@onready var player: Player = get_parent()


func _ready() -> void:
	refused.connect(func(_text: String) -> void: Sounds.play("no", Vector3.INF, -4.0))
	player.refused.connect(func(text: String) -> void: refused.emit(text))


func _physics_process(_delta: float) -> void:
	_update_hovered()
	aimed_pickup = _pick_pickup()
	_update_aim()
	# Stations draw their own outline, so the marker is only for open ground.
	marker.visible = aim_valid and not aim_station and not aimed_raider and not squad.selection().is_empty()
	marker.global_position = aim_point
	# Thicken the beam with distance, so far-off spots stay visible.
	var thickness := maxf(1.0, camera.global_position.distance_to(aim_point) / 10.0)
	marker.get_node("Beam").scale = Vector3(thickness, 1, thickness)


func _unhandled_input(event: InputEvent) -> void:
	if _switches_tool(event):
		return
	if event.is_action_pressed("select_aimed"):
		var fire := player.cold_fire_in_reach()
		if player.target_in_reach() or player.raider_in_sight():
			player.swing()
		elif aimed_pickup:
			aimed_pickup.take(player)
		elif hovered:
			squad.toggle(hovered)
		elif fire:
			if not fire.light():
				refused.emit("Need %d" % fire.price())
		else:
			player.swing()
	elif event.is_action_pressed("select_all"):
		squad.toggle_mob()
	elif event.is_action_pressed("select_armed"):
		squad.toggle_fighters()
	elif event.is_action_pressed("order_go"):
		_give_order()
	elif event.is_action_pressed("interact", true):  # Hold the key to add several.
		add_person(event.is_echo())
	elif event.is_action_pressed("order_follow"):
		if _has_selection():
			squad.order_follow()
			_confirm()
	elif event.is_action_pressed("order_hold"):
		if _has_selection():
			squad.order_free()
			_confirm()


## Number keys pick what you hold, and the mouse wheel goes through all of it.
func _switches_tool(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + Items.HAND_KINDS:
		player.hold(key.physical_keycode - KEY_1)
		return true
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		player.cycle(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return true
	return false


## Sends the people you picked. With nobody picked, the right ones go by themselves:
## fighters to a fight, and one free person to a job.
func _give_order() -> void:
	var who := squad.selection()
	var red := aim_station as Outpost
	var prey: Node3D = aimed_raider if aimed_raider else red if red and red.red else null
	if prey:
		if who.is_empty():
			who = squad.fighters()
		if who.is_empty():
			refused.emit("No fighters yet")
		else:
			squad.order_attack(prey, who)
			_confirm()
	elif aim_station:
		if not aim_station.is_affordable():
			refused.emit("Need %d" % aim_station.price())
			return
		if who.is_empty():
			if aim_station.free_slots() <= 0:
				var house := aim_station as Building
				if house and not house.has_goods():
					refused.emit("Go in yourself" if house.has_gift() else "Empty")
				else:
					refused.emit("Full" if aim_station.built and not house else "Someone's coming")
				return
			var volunteer := squad.volunteer(aim_station)
			if not volunteer:
				refused.emit("Nobody free")
				return
			who.append(volunteer)
		squad.order_station(aim_station, who)
		_confirm()
	elif aim_valid and _has_selection():
		squad.order_go(aim_point)
		_confirm()


## Someone new walks out from your fire, and finds something to do.
func add_person(quiet := false) -> void:
	if squad.workers.size() >= site.room():
		if not quiet:
			refused.emit("Full: take another fire" if site.room() < Squad.MAX_PEOPLE else "Full")
		return
	var worker := squad.call_person()
	if not worker:
		if not quiet:
			refused.emit("Need %d" % site.person_price())
	else:
		worker.face(camera.global_position)
		worker.acknowledge()
		Sounds.play("join", Vector3.INF, -4.0)


func _confirm() -> void:
	Sounds.play("yes", Vector3.INF, -8.0)


func _has_selection() -> bool:
	if squad.selection().is_empty():
		refused.emit("Press Q first")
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


func _pick_pickup() -> Pickup:
	var best: Pickup = null
	var best_angle := Pickup.ANGLE
	var from := camera.global_position
	for pickup: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		var to := pickup.global_position + Vector3.UP * 0.1 - from
		if to.length() < Pickup.REACH + 0.6 and (-camera.global_basis.z).angle_to(to) < best_angle:
			best = pickup
			best_angle = (-camera.global_basis.z).angle_to(to)
	return best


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
	if aimed_pickup:
		aim_valid = false
		return
	aim_valid = asin(clampf(forward.y, -1, 1)) < MAX_UPWARD_AIM
	var hit := _ray(from, from + forward * ORDER_RANGE, WORLD_LAYER | Station.PICK_LAYER)
	var on_marker := guide.fire and forward.angle_to(guide.fire.mark_point() - from) < MARKER_ANGLE
	if hit and hit.collider.get_parent() is Station and not on_marker:
		_aim_at_station(hit.collider.get_parent())
		aim_valid = true  # Looking up at a tower still counts.
		aim_point = aim_station.global_position
		return
	var fire := _pick_fire(from, forward)
	if fire:
		_aim_at_station(fire)
		aim_valid = true
		aim_point = fire.global_position
		return
	if not aim_valid:
		return
	var point: Vector3 = hit.position if hit else from + forward * ORDER_RANGE
	aim_point = world.walkable_point(point)


## The far-off fire you're pointing at. The guide's marker always counts, even with a hill
## in the way. For others you need to know about them and see the banner.
func _pick_fire(from: Vector3, forward: Vector3) -> Outpost:
	var best: Outpost = null
	var best_angle := FIRE_ANGLE
	for fire in site.fires:
		if not fire.known or from.distance_to(fire.global_position) > FIRE_RANGE and fire != guide.fire:
			continue
		var angle := forward.angle_to(fire.mark_point() - from)
		if angle < best_angle and (fire == guide.fire or _ray(from, fire.global_position + Vector3.UP * 7.5).is_empty()):
			best = fire
			best_angle = angle
	return best


func _aim_at_station(station: Station) -> void:
	if aim_station:
		aim_station.highlighted = false
	aim_station = station
	if aim_station:
		aim_station.highlighted = true


func _ray(from: Vector3, to: Vector3, mask := WORLD_LAYER) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return camera.get_world_3d().direct_space_state.intersect_ray(query)
