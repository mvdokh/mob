extends "res://tests/harness.gd"
## The map: what you've seen of the island, and going straight to one of your fires.
## Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(4)


func _far_fire() -> Outpost:
	var fires := site.outposts.filter(func(o: Outpost) -> bool: return o.global_position.length() > 350.0)
	return fires[0]


func _click_on_map(at: Vector3) -> void:
	await click(MOUSE_BUTTON_LEFT, root.get_final_transform() * hud.map.place(at))


func case_map_opens_and_closes() -> void:
	await tap(KEY_M)
	check(paused and hud.map.visible and not hud.get_node("Play").visible, "M opens it, and the game waits")
	check(not hud.menu.visible, "without the menu")
	await tap(KEY_M)
	check(not paused and not hud.map.visible and hud.get_node("Play").visible, "M closes it")
	await tap(KEY_M)
	await tap(KEY_ESCAPE)
	check(not paused and not hud.map.visible and not hud.menu.visible, "so does Esc, straight back to the game")
	var plan := world.plan
	var corner := hud.map.place(Vector3(plan.origin.x, 0, plan.origin.y))
	var other := hud.map.place(plan.point(plan.heights.size() - 1))
	check(Rect2(Vector2.ZERO, hud.map.size).encloses(Rect2(corner, other - corner)), "the whole island fits: %s to %s" % [corner, other])


func case_going_to_a_fire() -> void:
	var fire := _far_fire()
	site.supplies = 100
	fire.light()
	await select([1, 2, 3])
	squad.order_follow()
	await select([4])
	await frames(60 * 3)
	var stays := worker(6).global_position
	await tap(KEY_M)
	await _click_on_map(site.nearest_cold_fire(Vector3.ZERO).global_position)
	check(hud.map.visible and player.global_position.length() < 20.0, "a cold fire takes you nowhere")
	await _click_on_map(fire.global_position)
	check(not paused and not hud.map.visible, "clicking your fire closes the map")
	check(player.global_position.distance_to(fire.global_position) < 12.0, "and you're there, %d m from home" % player.global_position.length())
	for i in [1, 2, 3, 4]:
		check(worker(i).global_position.distance_to(player.global_position) < 10.0, "person %d came along" % i)
	check(worker(6).global_position.distance_to(stays) < 15.0, "the rest stayed home")
	await frames(60 * 3)
	check(player.is_on_floor() and player.global_position.distance_to(fire.global_position) < 12.0, "on solid ground")
	check(worker(1).order == Worker.Order.FOLLOW and worker(1).global_position.distance_to(player.global_position) < 10.0, "they still follow you")
	await tap(KEY_M)
	await _click_on_map(site.beacon.global_position)
	check(player.global_position.length() < 12.0, "and back home")


func case_no_leaving_a_fight() -> void:
	var fire := _far_fire()
	site.supplies = 100
	fire.light()
	spawn_raider(world.walkable_point(player.global_position + Vector3(14, 0, 0)))
	await frames(5)
	await tap(KEY_M)
	await _click_on_map(fire.global_position)
	check(hud.map.visible and player.global_position.length() < 20.0, "not with a raider this close")


func case_land_is_uncovered() -> void:
	var scout: Scout = main.get_node("Scout")
	await frames(60)
	var share := scout.seen.count(255) / float(scout.seen.size())
	check(share > 0.004 and share < 0.05, "at first you know %.1f%% of the map" % (share * 100))
	player.set_physics_process(false)
	player.global_position = world.on_ground(_far_fire().global_position)
	await frames(30)
	check(scout.seen.count(255) / float(scout.seen.size()) > share * 1.5, "and more wherever you go")
	var before := scout.seen.count(255)
	worker(1).global_position = world.on_ground(site.camps[3].global_position)
	await frames(60)
	check(scout.seen.count(255) > before, "or your people go")


func case_long_walks_are_faster() -> void:
	var w := worker(1)
	w.go_to(world.walkable_point(site.camps[0].global_position.move_toward(Vector3.ZERO, 30.0)))
	var fastest := 0.0
	for i in 60 * 6:
		await physics_frame
		fastest = maxf(fastest, Vector2(w.velocity.x, w.velocity.z).length())
	check(fastest > 5.5, "people run when it's far: %.1f m/s" % fastest)
	w.go_to(world.walkable_point(w.global_position + Vector3(12, 0, 0)))
	await frames(60)
	check(Vector2(w.velocity.x, w.velocity.z).length() < 6.1, "and walk when it isn't")


func case_guide_mentions_the_map() -> void:
	site.supplies = 100
	var fire := _far_fire()
	fire.light()
	var raider := spawn_raider(world.walkable_point(fire.global_position + Vector3(8, 0, 0)))
	raider.set_physics_process(false)
	raider.beacon = fire
	guide.update()
	check(guide.text == "Defend" and guide.hint.begins_with("M:"), "a raid far away: %s, %s" % [guide.text, guide.hint])
	guide._trips = Guide.TRIPS
	guide.update()
	check(guide.hint == "", "but not once you know")
