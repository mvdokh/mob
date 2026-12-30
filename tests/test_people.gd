extends "res://tests/harness.gd"
## People who look after themselves, the guide that says what's next, and their movement.
## Uses a real land. Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(3)


func _doing(what: Worker.Doing) -> int:
	return squad.workers.filter(func(w: Worker) -> bool: return w.doing() == what).size()


func case_people_find_work() -> void:
	foreman.enabled = true
	for i in 6:
		squad.settle(Vector3(i, 0, 5))
	# They also search houses, build and call new people, so someone is often between two
	# jobs. Give them a minute to all be settled at once.
	var armed := func() -> bool: return squad.fighters().size() == floori(squad.workers.size() / 2.0)
	var farmed := func() -> bool: return site.get_node("Farm").crew.size() == 3
	var busy := func() -> bool: return squad.workers.all(func(w: Worker) -> bool: return w.auto and w.doing() != Worker.Doing.FREE)
	await until(func() -> bool: return armed.call() and farmed.call() and site.get_node("Farm2").built and busy.call(), 60.0)
	check(armed.call(), "half of %d take up spears: %d" % [squad.workers.size(), squad.fighters().size()])
	check(farmed.call(), "the farm is full")
	check(site.get_node("Farm2").built, "they built the second one")
	check(busy.call(), "and nobody stands around")
	check(squad.fighters().all(func(w: Worker) -> bool: return w.global_position.length() < 20.0), "fighters patrol near home")


func case_people_gather() -> void:
	check(site.gather_spots.size() >= 8, "%d trees and rocks nearby" % site.gather_spots.size())
	var w := worker(1)
	var before := site.supplies
	w.gather(site.gather_spots[0])
	await until(func() -> bool: return w.is_carrying(), 30)
	check(w.is_carrying() and w.global_position.distance_to(site.gather_spots[0]) < 3.0, "someone fetches a bundle %d m away" % site.gather_spots[0].length())
	await until(func() -> bool: return site.supplies > before, 30)
	check(site.supplies == before + Worker.LOAD and w.global_position.length() < 6.0, "and brings it home for %d" % Worker.LOAD)
	check(w.order == Worker.Order.GATHER, "then goes back for more")
	await until(func() -> bool: return w.is_carrying(), 30)
	w.hold()
	check(not w.is_carrying(), "a new order drops it")


func case_your_orders_come_first() -> void:
	foreman.enabled = true
	await frames(60 * 4)
	await select([1, 2])
	var spot := world.walkable_point(Vector3(14, 0, 14))
	squad.order_go(spot)
	await until(func() -> bool: return worker(1).order == Worker.Order.HOLD and worker(2).order == Worker.Order.HOLD, 12)
	await frames(60 * 10)
	check(worker(1).global_position.distance_to(spot) < 3 and worker(2).global_position.distance_to(spot) < 3, "people stay where you put them")
	check(_doing(Worker.Doing.YOURS) == 2, "and the panel counts them")
	await tap(KEY_R)
	await frames(60 * 3)
	check(worker(1).auto and worker(1).doing() != Worker.Doing.FREE, "R sends them back to work")


func case_people_run_from_raiders() -> void:
	foreman.enabled = true
	var w := worker(1)
	w.global_position = world.walkable_point(Vector3(0, 0, -34))
	w.gather(w.global_position)
	await frames(5)
	var raider := spawn_raider(world.walkable_point(Vector3(0, 0, -43)))
	await until(func() -> bool: return w.gait == Worker.Gait.FLEE, 3)
	check(w.gait == Worker.Gait.FLEE, "someone with no spear runs from a raider")
	await frames(60 * 6)
	check(w.health == w.max_health and w.global_position.length() < 25.0, "and gets home unhurt")
	raider.take_damage(100)


func case_fighters_defend_by_themselves() -> void:
	foreman.enabled = true
	raids.enabled = true
	for w in people.slice(0, 5):
		w.arm()
	raids.clock = 0.1
	await frames(60 * 12)
	var camp := raids.camps[0]
	var fighters := squad.fighters()
	var middle := Vector3.ZERO
	for w in fighters:
		middle += w.global_position / fighters.size()
	check(middle.angle_to(camp) < 0.8 and middle.length() > 4.0, "fighters wait on the smoke's side, %d m out" % middle.length())
	await until(func() -> bool: return raids.number == 2, 60)
	check(raids.number == 2 and site.beacon.health == site.beacon.full_health, "and beat the first raid with no orders at all")


func case_hurt_fighters_pull_back() -> void:
	foreman.enabled = true
	var w := worker(1)
	w.arm()
	w.global_position = world.walkable_point(Vector3(0, 0, -30))
	w.hold()
	w.health = 3
	var raider := spawn_raider(world.walkable_point(Vector3(0, 0, -36)))
	raider.set_physics_process(false)
	await frames(60 * 8)
	check(not w.dead and w.global_position.length() < 13.0, "a badly hurt fighter falls back to the fire")
	raider.take_damage(100)
	w.health = 3
	await frames(60 * 20)
	check(w.health > 8, "and heals there, to %d" % w.health)


func case_last_stand() -> void:
	foreman.enabled = true
	for i in 4:
		squad.settle(Vector3(i, 0, 5))
	await frames(20)
	for w in squad.workers:
		w.armed = false
	foreman.set_physics_process(false)
	for i in 3:
		spawn_raider(world.walkable_point(Vector3(i - 1, 0, -5)))
	await frames(5)
	check(foreman._last_stand(get_nodes_in_group(&"raiders")), "with raiders at the fire and no fighters, everyone helps")
	check(squad.workers.filter(func(w: Worker) -> bool: return w.order == Worker.Order.ATTACK).size() >= 8, "all of them")
	await until(func() -> bool: return get_nodes_in_group(&"raiders").is_empty(), 40)
	check(get_nodes_in_group(&"raiders").is_empty(), "ten people beat three raiders, %d left" % squad.workers.size())


func case_foreman_leaves_your_supplies() -> void:
	foreman.enabled = true
	site.supplies = 10000
	for i in 20:
		commander.add_person(true)
	for house in site.buildings:
		house.loot.clear()
	for o in site.outposts.slice(0, 1):
		o.turn_red()
	site.supplies = 29
	await frames(60 * 6)
	check(squad.workers.size() == Site.HOME_ROOM, "a village of 20 would like a tower")
	check(site.get_node("Tower1").crew.is_empty() and site.supplies >= 29, "but leaves you enough for your next fire")
	site.supplies = 60
	await until(func() -> bool: return site.get_node("Tower1").perched_count() == 1, 30)
	check(site.get_node("Tower1").perched_count() == 1, "with plenty to spare, they build one and climb up")


func case_volunteers() -> void:
	# Pointing at a fire with nobody picked sends one suitable person.
	foreman.enabled = true
	await frames(60 * 12)
	site.supplies = 100
	var fire := site.nearest_cold_fire(Vector3.ZERO)
	guide.update()
	guide.fire = fire
	fire.known = true
	guide.set_physics_process(false)
	aim_at(fire.mark_point())
	await frames(3)
	check(commander.aim_station == fire, "you can point at the guide's marker from %d m away" % player.global_position.distance_to(fire.global_position))
	await click(MOUSE_BUTTON_RIGHT)
	check(fire.crew.size() == 1 and not fire.crew[0].armed and site.supplies < 100, "a right click sends one person")
	check(squad.selection().is_empty(), "without picking anyone")
	fire.crew[0].take_damage(100)
	await frames(2)
	check(site.supplies >= 100, "if they die on the way, you get your supplies back")


func case_every_way_to_light_a_fire() -> void:
	foreman.enabled = true
	await frames(10)
	var said := hud.get_node("Play/Message")
	var fire := site.nearest_cold_fire(Vector3.ZERO)
	fire.known = true
	guide.fire = fire
	guide.set_physics_process(false)
	aim_at(fire.mark_point())
	site.supplies = 3
	await frames(3)
	check(fire.label().ends_with("Need %d, have 3" % fire.price()), "too few supplies: %s" % fire.label().replace("\n", " / "))
	await click(MOUSE_BUTTON_RIGHT)
	check(said.text == "Need %d" % fire.price() and fire.crew.is_empty(), "and a click says %s" % said.text)
	site.supplies = 100
	for w in squad.workers:
		w.arm()
	await click(MOUSE_BUTTON_RIGHT)
	check(fire.crew.size() == 1, "with only fighters, one of them goes")
	await click(MOUSE_BUTTON_RIGHT)
	check(said.text == "Someone's coming" and fire.crew.size() == 1, "asking again says %s" % said.text)
	check("someone's coming" in fire.label(), "and so does the fire: %s" % fire.label())
	await tap(KEY_R)
	squad.order_free(squad.workers)
	await tap(KEY_G)
	aim_at(fire.mark_point())
	await click(MOUSE_BUTTON_RIGHT)
	check(fire.crew.size() == 1, "picking fighters works too")
	await until(func() -> bool: return fire.is_lit(), 55)
	check(fire.is_lit(), "and a fighter lights it")


func case_lighting_a_fire_yourself() -> void:
	var fire := site.nearest_cold_fire(Vector3.ZERO)
	player.global_position = fire.entry_point() + Vector3.UP * 0.1
	aim_at(fire.global_position + Vector3.UP * 1.2)
	site.supplies = 5
	await frames(5)
	await click(MOUSE_BUTTON_LEFT)
	check(fire.is_cold() and site.supplies == 5, "not without supplies")
	site.supplies = 40
	await frames(2)
	check("Left click" in hud.get_node("Play/Aim").text, "up close it says how: %s" % hud.get_node("Play/Aim").text.replace("\n", " / "))
	var cost := fire.price()
	await click(MOUSE_BUTTON_LEFT)
	check(fire.is_lit() and site.supplies == 40 - cost, "left click lights it for %d" % cost)
	site.supplies = 40
	var other := site.nearest_cold_fire(Vector3.ZERO)
	squad.order_station(other, [worker(1)] as Array[Worker])
	var left := site.supplies
	check(other.light() and other.is_lit(), "beating your own helper to it works")
	check(site.supplies == left and worker(1).auto, "costs nothing more, and frees them")


func case_red_fires_say_what_they_need() -> void:
	rival.enabled = true
	await frames(10)
	rival.enabled = false
	var camp := site.camps[0]
	check(camp.label() == "Red camp  %d guards\nBring %d fighters" % [Stronghold.GUARDS[0], Stronghold.GUARDS[0] + Outpost.MARGIN + 1], camp.label().replace("\n", " / "))


func case_guide_leads_to_a_win() -> void:
	foreman.enabled = true
	rival.enabled = true
	await frames(10)
	rival.enabled = false
	guide.update()
	check(guide.text == "Add people" and guide.keys == "E", "first: %s" % guide.text)
	site.supplies = 10000
	for i in 30:
		commander.add_person(true)
	site.supplies = 4
	guide.update()
	check(guide.text == "Go in and take what's inside" and guide.at != Vector3.INF, "home full, but broke: %s" % guide.text)
	for house in site.buildings:
		house.loot.clear()
	guide.update()
	check(guide.text.begins_with("Next fire: 4 of") and guide.keys == "", "nothing left to find: %s" % guide.text)
	site.supplies = 60
	guide.update()
	check(guide.text == "Light this fire" and guide.fire.is_cold() and guide.fire.known, "home full: %s" % guide.text)
	var first := guide.fire
	check(site.outposts.all(func(o: Outpost) -> bool: return o.global_position.length() >= first.global_position.length() or site.nearest_red_fire(o.global_position, 45.0)), "the nearest one")
	squad.order_station(first, [squad.volunteer(first)] as Array[Worker])
	guide.update()
	check(guide.fire != first, "someone's on the way, so: %s" % guide.text)
	for w in squad.workers.duplicate():
		if not w.armed and squad.fighters().size() < 6 and w.auto:
			w.arm()
	var red := site.nearest_cold_fire(site.camps[0].global_position)
	red.turn_red()
	site.supplies = 0
	guide.update()
	check(guide.text == "Take this fire" and guide.fire == red, "six fighters: %s" % guide.text)
	squad.order_attack(red, squad.fighters())
	guide.update()
	check(guide.text == "Go with them", "on their way: %s" % guide.text)
	squad.order_free(squad.fighters())
	while squad.fighters().size() < site.camps[0].fighters_needed():
		squad.settle(Vector3(squad.workers.size() % 10, 0, 5)).arm()
	guide.update()
	check(guide.fire == site.camps[0], "%d fighters: %s" % [squad.fighters().size(), guide.text])
	spawn_raider(world.walkable_point(Vector3(0, 0, -20)))
	await frames(10)
	guide.update()
	check(guide.text == "Defend", "raider at home: %s" % guide.text)


func case_bodies_move() -> void:
	Puppet.animate = true
	var w := worker(1)
	player.global_position = Vector3(3, 0.1, 9)
	var body: Puppet = w.get_node("Body")
	w.go_to(world.walkable_point(Vector3(-4, 0, 12)))
	var widest := 0.0
	for i in 60:
		await process_frame
		widest = maxf(widest, absf(body._legs[0].rotation.x - body._legs[1].rotation.x))
	check(widest > 0.6, "legs swing while walking, %.2f apart" % widest)
	w.hold()
	await frames(60)
	check(absf(body._legs[0].rotation.x - body._legs[1].rotation.x) < 0.15 or body.act == Puppet.Act.SIT, "and stop with them")
	var farm: Farm = site.get_node("Farm")
	farm.assign(w)
	await until(func() -> bool: return w.order == Worker.Order.WORK, 15)
	await frames(10)
	check(body.tool == Puppet.Tool.HOE and body.act == Puppet.Act.HOE, "farmers hoe")
	var low := INF
	var high := -INF
	for i in 120:
		await process_frame
		low = minf(low, body._arms[1].rotation.x)
		high = maxf(high, body._arms[1].rotation.x)
	check(high - low > 0.8, "up and down, by %.1f" % (high - low))
	w.arm()
	await frames(10)
	check(body.tool == Puppet.Tool.SPEAR and body._helmet.visible, "fighters carry a spear and wear a helmet")


func case_a_big_group_finds_places_quickly() -> void:
	await until(func() -> bool: return world.is_mapped(), 5)
	var slowest := 0
	var wrong := 0
	for middle: Vector3 in [Vector3(0, 0, -20), Vector3(25, 0, 5), Vector3(-22, 0, 12), Vector3(0, 0, 0), site.camps[0].global_position]:
		var from := Time.get_ticks_usec()
		var spots := squad.spots_around(middle, 40)
		slowest = maxi(slowest, Time.get_ticks_usec() - from)
		check(spots.size() == 40, "everyone gets a place around %.0f, %.0f" % [middle.x, middle.z])
		for spot in spots:
			var real := world.walkable_point(spot)
			if Vector2(real.x - spot.x, real.z - spot.z).length() > 0.8:
				wrong += 1
	check(wrong == 0, "%d of 200 places aren't somewhere people can stand" % wrong)
	print("  slowest group of 40: %.1f ms" % (slowest / 1000.0))


func case_a_friend_who_is_gone() -> void:
	var a := worker(1)
	var b := worker(2)
	a.global_position = world.on_ground(Vector3(8, 0, 8))
	b.global_position = world.on_ground(Vector3(9, 0, 8))
	for w: Worker in [a, b]:
		w.set_physics_process(false)
		w.auto = true
		w.hold()
		w.auto = true
	a._partner = b
	a._idle = Puppet.Act.TALK
	a._pastime_ends = Engine.get_physics_frames() + 6000
	check(a._pastime() == Puppet.Act.TALK, "two people chat")
	squad.workers.erase(b)
	b.free()
	a._update_pose()
	check(a._partner == null and a._pastime_ends < Engine.get_physics_frames() + 1000, "and when one is gone, the other finds something else to do")
