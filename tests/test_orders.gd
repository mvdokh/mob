extends "res://tests/harness.gd"
## Step 1: picking people and giving orders. Run everything with tests/run.sh


func case_start_and_pause() -> void:
	check(paused, "starts on the pause screen")
	await click(MOUSE_BUTTON_LEFT, Vector2(root.size) / 2)  # Events use window pixels.
	check(not paused, "a click starts the game")
	check(squad.selection().is_empty(), "the starting click isn't also a select")
	await tap(KEY_Q)
	aim_at(Vector3(0, 0, -30))
	await frames(3)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(30)
	await tap(KEY_ESCAPE)
	check(paused, "Esc pauses")
	var before := squad.workers[0].global_position
	await frames(60)
	check(before.distance_to(squad.workers[0].global_position) < 0.01, "workers freeze while paused")


func case_mouse_look() -> void:
	await click(MOUSE_BUTTON_LEFT, Vector2(root.size) / 2)
	check(not paused, "the game has started")
	var yaw := player.rotation.y
	var pitch := player.camera.rotation.x
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(100, 50)
	e.screen_relative = Vector2(100, 50)
	Input.parse_input_event(e)
	await frames(3)
	check(player.rotation.y < yaw, "mouse right turns right")
	check(player.camera.rotation.x < pitch, "mouse down looks down")


func case_pick_one_and_go() -> void:
	var w := squad.workers[2]
	var before := squad.workers[0].global_position
	aim_at(w.aim_center())
	await frames(3)
	check(commander.hovered == w, "aimed worker is highlighted")
	await click(MOUSE_BUTTON_LEFT)
	check(w.selected and squad.selection().size() == 1, "left click selects only that worker")
	var goal := Vector3(6, 0, -12)
	aim_at(goal)
	await frames(3)
	check(commander.aim_point.distance_to(goal) < 0.3, "marker sits where you point")
	await click(MOUSE_BUTTON_RIGHT)
	check(w.order == Worker.Order.GO, "right click sends them")
	await until(func() -> bool: return w.order == Worker.Order.HOLD, 10)
	check(w.global_position.distance_to(goal) < 0.6, "arrives at the spot, off by %.2f" % w.global_position.distance_to(goal))
	check(squad.workers[0].order == Worker.Order.HOLD and squad.workers[0].global_position.distance_to(before) < 0.1, "unselected workers stay put")


func case_group_goes_around_block() -> void:
	# The far side of the 9 m tall block, which the straight line runs through.
	await tap(KEY_Q)
	var goal := Vector3(15, 0, -28)
	squad.order_go(goal)
	var inside := 0
	for i in 60 * 15:
		await physics_frame
		for w in squad.workers:
			if in_block(w.global_position):
				inside += 1
		if squad.workers.all(func(w: Worker) -> bool: return w.order == Worker.Order.HOLD):
			break
	check(inside == 0, "nobody walks through a block")
	for w in squad.workers:
		check(w.order == Worker.Order.HOLD and w.global_position.distance_to(goal) < 4.0, "someone ends near the spot (%.1f m)" % w.global_position.distance_to(goal))
	check(min_gap() > 0.7, "nobody overlaps, closest pair %.2f m" % min_gap())


func case_follow() -> void:
	await tap(KEY_Q)
	await tap(KEY_F)
	player.global_position = Vector3(7, 0, 11)
	player.rotation.y = PI  # Walk toward +Z, away from them.
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await frames(60 * 4)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(player.global_position.z > 35, "the player ran, z=%.1f" % player.global_position.z)
	check(farthest() < 14, "followers keep up with a sprint, farthest %.1f m" % farthest())
	await frames(60 * 4)
	check(farthest() < 7, "followers close in when you stop, farthest %.1f m" % farthest())
	check(min_gap() > 0.7, "followers don't overlap, closest pair %.2f m" % min_gap())
	var before := positions()
	player.rotation.y = 0
	await frames(90)
	var after := positions()
	var drift := 0.0
	for i in before.size():
		drift = maxf(drift, before[i].distance_to(after[i]))
	check(drift < 0.3, "turning around doesn't shuffle them, drift %.2f m" % drift)


func case_follow_while_standing() -> void:
	# They come to you and stop where you can see them, without circling you.
	await tap(KEY_Q)
	await tap(KEY_F)
	var closest := INF
	for i in 60 * 4:
		await physics_frame
		for p: Vector3 in positions():
			closest = minf(closest, p.distance_to(player.global_position))
	check(closest > 1.5, "nobody crowds you, closest %.1f m" % closest)
	check(farthest() < 6, "everyone comes over, farthest %.1f m" % farthest())
	check(positions().all(func(p: Vector3) -> bool: return p.z < player.global_position.z - 1), "all stay in front of you")


func case_follow_back_and_forth() -> void:
	# Walk through your own followers a few times. You must never get stuck on them.
	player.global_position = Vector3(7, 0, 11)
	await tap(KEY_Q)
	await tap(KEY_F)
	key(KEY_W, true)
	for leg in 4:
		player.rotation.y = PI if leg % 2 == 0 else 0.0
		await frames(20)
		var start := player.global_position
		await frames(100)
		var walked := start.distance_to(player.global_position)
		check(walked > 7.5, "leg %d isn't blocked by followers, walked %.1f of 8.3 m" % [leg, walked])
	key(KEY_W, false)
	await frames(240)
	check(farthest() < 7, "they regroup afterwards, farthest %.1f m" % farthest())


func case_hold_midway() -> void:
	await select([1, 2])
	aim_at(Vector3(-4, 0, -14))
	await frames(3)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(50)
	var w := squad.workers[0]
	check(w.velocity.length() > 2, "worker is on the move")
	var at := w.global_position
	await tap(KEY_R)
	await frames(60)
	check(w.order == Worker.Order.HOLD and w.global_position.distance_to(at) < 1.0, "R stops them, slid %.2f m" % w.global_position.distance_to(at))
	check(w.auto, "and leaves them to find their own work")


func case_split_orders() -> void:
	# The point of the prototype: different workers doing different things.
	await select([1, 2])
	await tap(KEY_F)
	await select([5])
	aim_at(Vector3(8, 0, -10))
	await frames(3)
	await click(MOUSE_BUTTON_RIGHT)
	await frames(10)
	var o := people.slice(0, 5).map(func(w: Worker) -> int: return w.order)
	check(o == [Worker.Order.FOLLOW, Worker.Order.FOLLOW, Worker.Order.HOLD, Worker.Order.HOLD, Worker.Order.GO], "each keeps its own order: %s" % str(o))


func case_aiming_limits() -> void:
	player.global_position = Vector3(4, 0, 11)
	aim_at(Vector3(4, 0, -20))
	await frames(3)
	await click(MOUSE_BUTTON_RIGHT)
	check(hud.get_node("Play/Message").text == "Press Q first", "ordering nobody says what to do")
	await select([3])
	player.rotation.y = 0
	player.camera.rotation.x = deg_to_rad(5)
	await frames(3)
	check(commander.aim_valid and commander.aim_point.z < -45, "aiming at the horizon means far that way, z=%.1f" % commander.aim_point.z)
	player.camera.rotation.x = deg_to_rad(40)
	await frames(3)
	check(not commander.aim_valid and not commander.marker.visible, "aiming at the sky is not a place")
	aim_at(Vector3(12, 1.0, -20))
	await frames(3)
	check(not in_block(commander.aim_point) and commander.aim_point.distance_to(Vector3(12, 0, -20)) < 2, "aiming at a block means beside it")


func case_picking() -> void:
	var w := squad.workers[0]
	for i in range(1, 6):  # Out of the way.
		squad.workers[i].global_position = Vector3(20, 0, 20 + i)
	w.global_position = Vector3(0, 0, -29)
	await frames(3)
	aim_at(w.aim_center() + Vector3(1.4, 0, 0))
	await frames(3)
	check(commander.hovered == w, "near miss at 40 m still picks the worker")
	aim_at(w.aim_center() + Vector3(5, 0, 0))
	await frames(3)
	check(commander.hovered == null, "a wide miss doesn't")
	w.global_position = Vector3(0, 0, 5)
	aim_at(w.global_position + Vector3(0.9, 0, 0))
	await frames(3)
	check(commander.hovered == null, "up close, the ground beside a worker isn't the worker")
	for height: float in [0.2, 1.5]:
		aim_at(w.global_position + Vector3(0, height, 0))
		await frames(3)
		check(commander.hovered == w, "feet and head both count (%.1f m up)" % height)
	w.global_position = Vector3(-14, 0, -22)
	aim_at(w.aim_center())
	await frames(3)
	check(commander.hovered == null, "can't pick through a block")


func case_jumping() -> void:
	var ground := player.global_position.y
	var highest := 0.0
	key(KEY_SPACE, true)
	for i in 60:
		await physics_frame
		highest = maxf(highest, player.global_position.y - ground)
	check(highest > 1.0 and highest < 1.6, "a jump goes %.2f m up" % highest)
	check(player.is_on_floor() and absf(player.global_position.y - ground) < 0.05, "and holding the key doesn't start another")
	key(KEY_SPACE, false)
	await frames(5)
	await tap(KEY_SPACE)
	await frames(14)
	check(not player.is_on_floor(), "up again")
	highest = player.global_position.y - ground
	await tap(KEY_SPACE)
	for i in 30:
		await physics_frame
		highest = maxf(highest, player.global_position.y - ground)
	check(highest < 1.6, "but not from thin air")
	await frames(30)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	player.rotation.y = PI
	await frames(30)
	var from := player.global_position
	await tap(KEY_SPACE)
	await until(func() -> bool: return player.is_on_floor(), 2.0)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(player.global_position.distance_to(from) > 5.0, "a running jump carries you %.1f m" % player.global_position.distance_to(from))
