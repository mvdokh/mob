extends "res://tests/harness.gd"
## Day, night and weather: they come and go as planned, and change nothing but the view.
## Run everything with tests/run.sh

const RULES: Array[String] = ["unit", "worker", "raider", "raids", "rival", "foreman", "squad", "scout", "site",
	"station", "outpost", "farm", "armory", "watchtower", "guide", "world", "world_plan", "commander"]

var weather: Weather


func make_plan() -> WorldPlan:
	Puppet.animate = true
	return WorldPlan.generate(3)


func _start(hour: float, kind: Weather.Kind) -> void:
	weather = main.get_node("Weather")
	weather.jump(hour, kind)


func _posts() -> Array:
	return get_nodes_in_group(&"torches").filter(func(t: Torch) -> bool: return t.is_post and t.is_visible_in_tree())


func case_day_turns_to_night() -> void:
	_start(12.0, Weather.Kind.CLEAR)
	check(Weather.dark == 0.0 and weather.sun.light_energy > 1.4, "noon is bright")
	var noon := weather.sun.global_basis.z.y
	_start(17.8, Weather.Kind.CLEAR)
	check(weather.sun.global_basis.z.y < 0.1 and noon > 0.7, "the sun is low in the evening")
	check(weather.sun.light_color.b < 0.4, "and orange")
	_start(23.0, Weather.Kind.CLEAR)
	check(Weather.dark == 1.0, "it gets dark")
	check(weather.sun.light_energy > 0.2 and weather.sun.light_color.b > weather.sun.light_color.r, "with some blue moonlight")
	check(weather.sun.global_basis.z.y > 0.3, "from above")
	# No jumps in brightness anywhere in the day.
	var worst := 0.0
	var brightest := 0.0
	var last := -1.0
	for i in 2400:
		weather.hour = i * 0.01
		weather._apply()
		if last >= 0.0:
			worst = maxf(worst, absf(weather.sun.light_energy - last))
		last = weather.sun.light_energy
		brightest = maxf(brightest, last)
	check(worst < 0.02 * brightest, "light changes smoothly, by %.1f%% at most" % (100.0 * worst / brightest))
	_start(10.0, Weather.Kind.CLEAR)
	var seconds := 0
	while weather.hour >= 10.0 or seconds < 60:
		weather._process(1.0)
		seconds += 1
	while weather.hour < 10.0:
		weather._process(1.0)
		seconds += 1
	check(seconds > 360 and seconds < 540, "a day takes %.1f minutes" % (seconds / 60.0))


func case_torches_at_night() -> void:
	site.show_huts(6)
	_start(12.0, Weather.Kind.CLEAR)
	await frames(60)
	check(_posts().size() >= 6, "%d torches stand around" % _posts().size())
	check(_posts().all(func(t: Torch) -> bool: return not t._fire.visible), "none burn by day")
	check(not player._torch.lit, "and you don't carry one")
	for i in 9:
		squad.settle(world.walkable_point(Vector3(i - 4, 0, 8)))
	_start(23.0, Weather.Kind.CLEAR)
	await frames(60 * 4)
	check(_posts().all(func(t: Torch) -> bool: return t._fire.visible), "all of them burn at night")
	check(player._torch.lit, "you hold one up")
	for w in squad.workers:
		w.go_to(world.walkable_point(Vector3(randf_range(-14, 14), 0, 18)))
	await frames(80)
	var bearers := squad.workers.filter(func(w: Worker) -> bool: return w.get_node("Body")._torch != null)
	check(bearers.size() >= 4 and bearers.size() <= 6, "%d of %d people have one" % [bearers.size(), squad.workers.size()])
	check(bearers.any(func(w: Worker) -> bool: return w.get_node("Body")._torch.lit), "and raise it when they walk")
	var burning := get_nodes_in_group(&"torches").filter(func(t: Torch) -> bool: return t._light.is_visible_in_tree() and t._share > 0.5)
	check(burning.size() <= Torch.MOST_LIGHTS and burning.size() > 3, "%d throw light" % burning.size())
	bearers[0].take_damage(100)
	await frames(3)
	check(not bearers[0].get_node("Body")._torch.lit, "a torch goes out when its bearer falls")
	_start(9.0, Weather.Kind.CLEAR)
	await frames(60 * 4)
	check(_posts().all(func(t: Torch) -> bool: return not t._fire.visible), "they go out in the morning")


func case_rain_comes_and_goes() -> void:
	_start(12.0, Weather.Kind.CLEAR)
	weather.kind = Weather.Kind.RAIN
	weather._spell_left = 60.0
	weather._process(1.0)
	check(weather.rain == 0.0 and not weather._drops.visible, "clouds gather before the first drop")
	for i in 40:
		weather._process(1.0)
	check(weather.rain == 1.0 and weather._drops.visible, "then it rains")
	check(weather.wetness > 0.9, "and the ground is soaked")
	check(weather.sun.light_energy < 0.6, "under a gray sky")
	weather.kind = Weather.Kind.CLEAR
	weather._spell_left = 200.0
	for i in 25:
		weather._process(1.0)
	check(weather.rain == 0.0 and weather.wetness > 0.5, "puddles stay a while after it stops")
	for i in 80:
		weather._process(1.0)
	check(weather.wetness == 0.0, "and dry up")
	weather.hour = 12.0
	weather.kind = Weather.Kind.FOG
	weather._spell_left = 60.0
	for i in 40:
		weather._process(1.0)
	check(Weather.mist == 1.0 and weather.environment.environment.fog_density > 0.006, "fog rolls in")


func case_every_first_sunset_is_clear() -> void:
	weather = main.get_node("Weather")
	var rainy := 0
	var seen := {}
	for luck in 30:
		world.plan.land_seed = luck
		weather.jump(Weather.MORNING, Weather.Kind.CLEAR)
		weather._ready()
		var had_rain := false
		var worst := 0.0
		for i in 230:
			weather._process(1.0)
			had_rain = had_rain or weather.rain > 0.5
			if weather.hour > 17.3 and weather.hour < 19.0:
				worst = maxf(worst, maxf(weather.clouds, Weather.mist))
		rainy += 1 if had_rain else 0
		if worst > 0.05:
			check(false, "land %d has %.2f clouds at sunset" % [luck, worst])
		for i in 1200:
			weather._process(1.0)
			seen[weather.kind] = true
	check(rainy > 10 and rainy < 30, "it rained on %d of 30 first days" % rainy)
	check(seen.size() == 4, "every kind of weather turns up later")


func case_weather_changes_no_rules() -> void:
	for file in RULES:
		var code := FileAccess.get_file_as_string("res://scripts/%s.gd" % file)
		check(code.length() > 100 and not "Weather" in code, "%s doesn't know about the weather" % file)
	var walked: Array[float] = []
	var marched: Array[float] = []
	var w := worker(1)
	var from := world.walkable_point(Vector3(-6, 0, 10))
	# The very first walk starts from a standstill in a crowd, so it only warms up.
	for sky: Array in [[12.0, Weather.Kind.CLEAR], [12.0, Weather.Kind.CLEAR], [0.0, Weather.Kind.RAIN], [0.0, Weather.Kind.FOG]]:
		_start(sky[0], sky[1])
		w.global_position = from
		w.go_to(world.walkable_point(Vector3(10, 0, 10)))
		var raider := spawn_raider(world.walkable_point(Vector3(0, 0, -40)))
		var start := raider.global_position
		await frames(90)
		walked.append(w.global_position.distance_to(from))
		marched.append(raider.global_position.distance_to(start))
		raider.queue_free()
		await frames(5)
	walked.remove_at(0)
	marched.remove_at(0)
	check(walked.max() - walked.min() < 0.3, "people walk as far in any weather: %.1f, %.1f and %.1f m" % walked)
	check(marched.max() - marched.min() < 0.3, "so do raiders: %.1f, %.1f and %.1f m" % marched)


func case_time_stops_while_paused() -> void:
	_start(15.0, Weather.Kind.CLEAR)
	await frames(5)
	main.pause()
	var before := weather.hour
	await frames(60)
	check(weather.hour == before, "the sun waits while you're paused")
	main.resume()
	await frames(30)
	check(weather.hour > before, "and moves on after")
