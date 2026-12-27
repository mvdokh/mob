extends SceneTree
## Shared by the test files: boots the real game, sends real input events, reports.
## The rival and the foreman are off unless a case turns them on, so nobody moves without
## an order. The land is the flat test map unless a test file overrides make_plan().

var main: Node3D
var player: Player
var squad: Squad
var commander: Commander
var hud: Hud
var site: Site
var raids: Raids
var world: World
var rival: Rival
var foreman: Foreman
var guide: Guide
var people: Array[Worker] = []     ## Everyone who was there at the start.
var failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var case_name := "case_" + (args[0] if args else "")
	if not has_method(case_name):
		print("unknown case: ", case_name)
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	World.next_plan = make_plan()
	adopt(load("res://scenes/main.tscn").instantiate())
	root.add_child(main)
	current_scene = main
	await frames(5)
	if not case_name in ["case_start_and_pause", "case_mouse_look"]:  # These start with a real click.
		main.resume()
	await frames(10)
	await call(case_name)
	print("%s %s" % ["FAIL" if failures else "ok  ", args[0]])
	if Sounds.enabled:
		main.get_node("Sounds").hush()
		OS.delay_msec(200)
		await process_frame
	quit(1 if failures else 0)


func make_plan() -> WorldPlan:
	return WorldPlan.flat()


func adopt(scene: Node3D) -> void:
	main = scene
	player = main.get_node("Player")
	squad = main.get_node("Squad")
	hud = main.get_node("Hud")
	site = main.get_node("Site")
	raids = main.get_node("Raids")
	world = main.get_node("World")
	commander = player.get_node("Commander")
	guide = main.get_node("Guide")
	rival = main.get_node("Rival")
	foreman = main.get_node("Foreman")
	raids.enabled = false
	rival.enabled = false
	foreman.enabled = false
	people.assign(squad.get_children().filter(func(n: Node) -> bool: return n is Worker))
	for raider: Node in get_nodes_in_group(&"raiders"):  # A reloaded game starts before this does.
		raider.queue_free()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("  %s %s" % ["pass" if ok else "FAIL", what])


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func until(condition: Callable, seconds: float) -> void:
	for i in int(seconds * 60):
		if condition.call():
			return
		await physics_frame


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func click(button: MouseButton, at := Vector2.ZERO) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await frames(2)


func aim_at(point: Vector3) -> void:
	var to := point - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func in_block(p: Vector3) -> bool:
	for b in world.plan.blocks:
		if absf(p.x - b[0]) < b[2] / 2.0 and absf(p.z - b[1]) < b[4] / 2.0:
			return true
	return false


func positions() -> Array:
	return squad.workers.map(func(w: Worker) -> Vector3: return w.global_position)


func farthest() -> float:
	return positions().map(func(p: Vector3) -> float: return p.distance_to(player.global_position)).max()


func min_gap() -> float:
	var best := INF
	var p := positions()
	for i in p.size():
		for j in range(i + 1, p.size()):
			best = minf(best, p[i].distance_to(p[j]))
	return best


func worker(number: int) -> Worker:
	var w: Variant = people[number - 1]
	return w if is_instance_valid(w) and not w.dead else null


func select(numbers: Array) -> void:
	for i in people.size():
		if is_instance_valid(people[i]) and people[i].selected != (i + 1 in numbers):
			squad.toggle(people[i])
	await frames(1)


## Points at the middle of a station and right clicks.
func send_to(station: Station) -> void:
	aim_at(station.global_position + Vector3.UP * station.size.y / 2)
	await frames(3)
	check(commander.aim_station == station, "pointing at the %s finds it" % station.title.to_lower())
	await click(MOUSE_BUTTON_RIGHT)


## A place on the route from home to `goal`, this many meters before the end.
func on_the_way(goal: Vector3, meters: float) -> Vector3:
	var query := NavigationPathQueryParameters3D.new()
	var result := NavigationPathQueryResult3D.new()
	query.map = world.get_world_3d().navigation_map
	query.start_position = world.walkable_point(goal)
	query.target_position = world.walkable_point(Vector3(0, 0, 6))
	query.path_search_max_polygons = 0
	NavigationServer3D.query_path(query, result)
	for i in range(1, result.path.size()):
		var gap := result.path[i].distance_to(result.path[i - 1])
		if gap >= meters:
			return world.walkable_point(result.path[i - 1].move_toward(result.path[i], meters))
		meters -= gap
	return result.path[-1]


func spawn_raider(at: Vector3) -> Raider:
	var raider: Raider = raids.raider_scene.instantiate()
	raider.site = site
	raider.position = at
	raids.add_child(raider)
	return raider
