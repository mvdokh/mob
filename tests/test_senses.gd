extends "res://tests/harness.gd"
## What you see and hear, switched on. The other tests leave animation and sound off.
## Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	Sounds.enabled = true
	Puppet.animate = true
	return WorldPlan.generate(3)


func _heard(sound: String) -> int:
	return Sounds.played.get(sound, 0)


func case_sounds_for_what_happens() -> void:
	player.global_position = world.walkable_point(Vector3(0, 0, 14))
	await frames(5)
	var held := InputEventKey.new()
	held.physical_keycode = KEY_W
	held.pressed = true
	Input.parse_input_event(held)
	await frames(60)
	held = held.duplicate()
	held.pressed = false
	Input.parse_input_event(held)
	check(_heard("step") >= 2, "%d footsteps in a second" % _heard("step"))
	await tap(KEY_E)
	check(_heard("join") == 1, "a new person")
	aim_at(Vector3(30, 1, 11))
	await frames(2)
	await click(MOUSE_BUTTON_LEFT)
	check(_heard("swing") == 1, "a swing")
	spawn_raider(player.global_position - player.global_basis.z * 2.0)
	await frames(40)
	await click(MOUSE_BUTTON_LEFT)
	check(_heard("hit") >= 1, "a hit")
	site.supplies = 0
	await tap(KEY_E)
	check(_heard("no") == 1, "a refusal")
	raids.enabled = true
	raids.clock = 0.0
	await frames(3)
	check(_heard("horn") == 1, "a horn when raiders gather")
	site.nearest_cold_fire(Vector3.ZERO)._complete()
	check(_heard("ignite") == 1, "a fire catching")
	main.finish(true)
	check(_heard("win") == 1, "a tune for winning")


func case_places_sound_different() -> void:
	var sounds: Sounds = main.get_node("Sounds")
	var shore := Vector3.INF
	for i in world.plan.heights.size():
		var height := world.plan.heights[i] - world.plan.sea_level
		if height > 0.5 and height < 1.5:
			shore = world.plan.point(i)
			break
	check(sounds._closeness_to_sea(shore) > 0.6, "the sea is loud on the shore")
	check(sounds._closeness_to_sea(Vector3.ZERO) < sounds._closeness_to_sea(shore), "and quieter at home")
	check(site.beacon._crackle.playing, "your fire crackles")
	check(not site.outposts[0]._crackle.playing, "a cold one doesn't")
	await tap(KEY_N)
	check(AudioServer.is_bus_mute(0), "N mutes")
	await tap(KEY_N)
	check(not AudioServer.is_bus_mute(0), "and unmutes")


func case_night_and_rain_sound_different() -> void:
	var sounds: Sounds = main.get_node("Sounds")
	var weather: Weather = main.get_node("Weather")
	player.global_position = world.walkable_point(Vector3(0, 0, 14))
	var loud := func(voice: AudioStreamPlayer) -> float: return db_to_linear(voice.volume_db)
	weather.jump(12.0, Weather.Kind.CLEAR)
	await frames(60 * 5)
	check(loud.call(sounds._birds) > 0.1 and loud.call(sounds._night) < 0.02, "birds by day")
	weather.jump(0.0, Weather.Kind.CLEAR)
	await frames(60 * 5)
	check(loud.call(sounds._birds) < 0.02 and loud.call(sounds._night) > 0.1, "crickets by night")
	weather.jump(0.0, Weather.Kind.RAIN)
	await frames(60 * 5)
	check(loud.call(sounds._rain) > 0.4 and loud.call(sounds._night) < 0.02, "and in the rain, only rain")


func case_bodies_bend() -> void:
	var w := worker(1)
	var body: Puppet = w.get_node("Body")
	player.global_position = Vector3(3, 0.1, 9)
	w.go_to(world.walkable_point(Vector3(-4, 0, 14)))
	await frames(20)
	var most := 0.0
	var lowest := INF
	for i in 40:
		await process_frame
		for k in 2:
			most = maxf(most, -body._shins[k].rotation.x)
			var sole: float = body._feet[k].global_position.y - w.global_position.y - Puppet.ANKLE
			lowest = minf(lowest, sole)
	check(most > 0.6, "knees fold while running, by %.1f" % most)
	check(lowest > -0.08 and lowest < 0.06, "feet reach the ground and stay above it, %.2f m" % lowest)
	w.go_to(world.walkable_point(Vector3(0, 0, 5)))
	await until(func() -> bool: return w.order == Worker.Order.HOLD, 10)
	w.dismiss()
	w._idle = Puppet.Act.SIT  # One of a few things they might do.
	w._pastime_ends = Engine.get_physics_frames() + 9999
	await until(func() -> bool: return body.act == Puppet.Act.SIT, 8)
	await frames(60)
	check(body._upper.position.y < 0.3, "people sit down by the fire")
	w.take_damage(100)
	await frames(60)
	check(is_instance_valid(w) and body.rotation.x > 1.4 and body.position.y > 0.05, "the fallen lie on the ground")
	await frames(60 * 7)
	check(not is_instance_valid(w), "and are gone after a while")
