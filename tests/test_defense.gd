extends "res://tests/harness.gd"
## Step 2: stations, fighting, raids and endings. Run everything with tests/run.sh


func case_farm_brings_supplies() -> void:
	var farm: Farm = site.get_node("Farm")
	await select([4, 5])
	await send_to(farm)
	await until(func() -> bool: return farm.present().size() == 2, 6)
	check(farm.present().size() == 2, "both farmers get to work")
	check(worker(4).doing() == Worker.Doing.FARMING, "the panel says so")
	var before := site.supplies
	await frames(60 * 21)
	check(absi(site.supplies - before - 6) <= 1, "2 farmers bring about 6 in 21 s, got %d" % (site.supplies - before))
	await tap(KEY_F)
	before = site.supplies
	await frames(60 * 4)
	check(farm.crew.is_empty() and site.supplies == before, "calling them away stops the farm")


func case_farm_overflow_stands_guard() -> void:
	var farm: Farm = site.get_node("Farm")
	await tap(KEY_Q)
	await send_to(farm)
	await until(func() -> bool: return squad.workers.all(func(w: Worker) -> bool: return w.order != Worker.Order.GO), 10)
	check(farm.present().size() == 3, "only 3 of 6 farm")
	var guards := squad.workers.filter(func(w: Worker) -> bool: return w.order == Worker.Order.HOLD)
	check(guards.size() == 3, "the other 3 guard it")
	check(guards.all(func(w: Worker) -> bool: return w.global_position.distance_to(farm.global_position) < 7), "right beside it")


func case_build_tower_and_shoot() -> void:
	var tower: Watchtower = site.get_node("TowerNorth")
	player.global_position = Vector3(-5, 0, -8)
	await select([3])
	await send_to(tower)
	var w := worker(3)
	await until(func() -> bool: return tower.built, 20)
	check(tower.built and site.supplies == 0, "building costs 20 supplies, %d left" % site.supplies)
	await frames(5)
	check(w.perched and w.global_position.y > 3, "the builder climbs up")
	var raider := spawn_raider(Vector3(1, 0, -32))
	await until(func() -> bool: return raider.health < raider.max_health, 6)
	check(raider.health < raider.max_health, "shoots a raider in range")
	check(raider.global_position.distance_to(w.global_position) > 8, "from a distance")
	await tap(KEY_F)
	await frames(30)
	check(not w.perched and w.global_position.y < 0.5 and tower.crew.is_empty(), "comes down when called")


func case_building_needs_supplies() -> void:
	var tower: Watchtower = site.get_node("TowerSouth")
	site.supplies = 5
	player.global_position = Vector3(8, 0, 11)
	await select([4])
	await send_to(tower)
	check(tower.crew.is_empty() and site.supplies == 5, "nobody goes without enough supplies")
	check(hud.get_node("Play/Message").text == "Need 20", "and it says how many you need")
	site.earn(20)
	await click(MOUSE_BUTTON_RIGHT)
	check(tower.crew.size() == 1 and site.supplies == 5, "sending someone pays right away")
	await tap(KEY_R)
	check(tower.crew.is_empty() and site.supplies == 25, "calling them back returns it")
	await click(MOUSE_BUTTON_RIGHT)
	await until(func() -> bool: return tower.built, 20)
	check(tower.built and site.supplies == 5, "it's only paid for once")
	await tap(KEY_R)
	check(tower.built and site.supplies == 5, "and nothing comes back once it's built")


func case_armory_gives_spears() -> void:
	var armory: Armory = site.get_node("Armory")
	await select([1, 2, 3])
	await send_to(armory)
	await until(func() -> bool: return squad.fighters().size() == 3, 14)
	var armed := squad.fighters()
	check(armed.size() == 3 and site.supplies == 20, "three people get spears, for free")
	check(armed.all(func(w: Worker) -> bool: return w.auto), "then they find their own work")
	await select([])
	await tap(KEY_G)
	check(squad.selection() == armed, "G selects the fighters")
	await send_to(site.get_node("Farm"))
	await until(func() -> bool: return armed.all(func(w: Worker) -> bool: return w.order == Worker.Order.HOLD), 10)
	check(site.get_node("Farm").crew.is_empty(), "they don't farm, they guard")
	await tap(KEY_G)
	check(squad.selection().is_empty(), "G again drops them")


func case_tending_the_fire() -> void:
	site.beacon.take_damage(20)
	await select([3])
	await send_to(site.beacon)
	await until(func() -> bool: return worker(3).order == Worker.Order.WORK, 5)
	var before := site.beacon.health
	await frames(60 * 6)
	check(absi(site.beacon.health - before - 7) <= 1, "tending restores about 7 in 6 s, got %d" % (site.beacon.health - before))
	await until(func() -> bool: return worker(3).auto, 15)
	check(site.beacon.health == Beacon.MAX_HEALTH and worker(3).auto, "once it's mended they go back to their own work")


func case_adding_people() -> void:
	player.global_position = Vector3(30, 0, 40)
	await tap(KEY_E)
	check(squad.workers.size() == 7 and site.supplies == 10, "E adds someone for 10, from anywhere")
	check(squad.workers[6].global_position.distance_to(site.beacon.global_position) < 6, "they start by your fire")
	site.supplies = 9
	await tap(KEY_E)
	check(squad.workers.size() == 7 and site.supplies == 9, "not without supplies")
	site.supplies = 1000
	var paid := 0
	var first := site.person_price()
	for i in 20:
		if squad.workers.size() < Site.HOME_ROOM:
			paid += site.person_price()
		await tap(KEY_E)
	check(squad.workers.size() == Site.HOME_ROOM and site.supplies == 1000 - paid, "a full home charges nothing, %d left" % site.supplies)
	check(first == 10 and site.person_price() > first, "people cost more as you grow: %d, then %d" % [first, site.person_price()])
	var held := InputEventKey.new()
	held.physical_keycode = KEY_E
	held.pressed = true
	squad.workers[11].take_damage(100)
	squad.workers[10].take_damage(100)
	Input.parse_input_event(held)
	await frames(2)
	var again := held.duplicate()
	again.echo = true
	Input.parse_input_event(again)
	await frames(2)
	check(squad.workers.size() == Site.HOME_ROOM, "holding E keeps adding")


func case_guards_fight_and_return() -> void:
	player.global_position = Vector3(30, 0, 40)  # Too far to rally anyone.
	var post := worker(3).global_position
	for n in 3:
		worker(n + 2).arm()
	var raider := spawn_raider(Vector3(0, 0, 14))
	await until(func() -> bool: return not is_instance_valid(raider) or raider.dead, 15)
	check(not is_instance_valid(raider) or raider.dead, "three spears beat one raider")
	check(squad.workers.size() == 6, "without losing anyone")
	await frames(60 * 4)
	check(worker(3).global_position.distance_to(post) < 1.3, "then return to their post")


func case_rally_speeds_up_fighting() -> void:
	var taken: Array[float] = []
	for spot: Vector3 in [Vector3(30, 0, 40), Vector3(-26, 0, 14)]:
		player.global_position = spot
		var w := worker(1)
		w.global_position = Vector3(-26, 0, 18)
		w.armed = false
		w.arm()
		var raider := spawn_raider(Vector3(-26, 0, 20))
		raider.max_health = 60
		raider.health = 60
		w.max_health = 500
		w.health = 500
		var start := Engine.get_physics_frames()
		await until(func() -> bool: return raider.dead, 60)
		taken.append((Engine.get_physics_frames() - start) / 60.0)
	check(taken[1] < taken[0] * 0.75, "being close speeds them up: %.1f s alone, %.1f s with you" % taken)


func case_spears_fight_on_the_way() -> void:
	player.global_position = Vector3(0, 0, 40)
	for n: int in [1, 2, 3]:
		worker(n).arm()
	var raider := spawn_raider(Vector3(-26, 0, 22))
	raider.set_physics_process(false)  # Stands still, right on their path.
	for n: int in [1, 2, 3, 4]:
		worker(n).go_to(Vector3(-40, 0, 32 + n))
	await until(func() -> bool: return raider.dead, 20)
	check(raider.dead, "spears sent past a raider stop and kill it")
	check(worker(4).foe == null, "an unarmed worker keeps running")
	await until(func() -> bool: return worker(1).order == Worker.Order.HOLD, 15)
	check(worker(1).global_position.distance_to(Vector3(-40, 0, 33)) < 3, "then spears carry on to where they were sent")


func case_workers_die() -> void:
	var farm: Farm = site.get_node("Farm")
	await select([5])
	await send_to(farm)
	await until(func() -> bool: return farm.present().size() == 1, 6)
	spawn_raider(farm.global_position + Vector3(6, 0, 0))
	spawn_raider(farm.global_position + Vector3(6, 0, 2))
	await until(func() -> bool: return worker(5) == null, 20)
	check(worker(5) == null and squad.workers.size() == 5, "two raiders kill a lone farmer")
	check(farm.crew.is_empty(), "which frees the farm spot")
	check(main.people_lost == 1, "and counts as a loss")
	await frames(120)


func case_retreat_beats_chasing() -> void:
	# Pulling a farmer out in time has to work, or scouting the raid is pointless.
	var w := worker(1)
	w.global_position = Vector3(-30, 0, -20)
	w.hold()
	await frames(5)
	spawn_raider(Vector3(-34, 0, -20))
	await frames(10)
	await select([1])
	w.go_to(Vector3(-2, 0, 5))
	await until(func() -> bool: return w.order == Worker.Order.HOLD, 15)
	check(not w.dead and w.health >= w.max_health - 2, "gets away with %d of %d health" % [w.health, w.max_health])


func case_losing_and_restarting() -> void:
	for w in squad.workers.duplicate():
		w.take_damage(100)
	site.beacon.health = 6
	spawn_raider(Vector3(0, 0, -6))
	site.supplies = 77
	await until(func() -> bool: return main.over, 15)
	check(main.over and paused, "the beacon going out ends the run")
	check(hud.get_node("End").visible and hud.get_node("End/Box/Title").text == "Your fire went out", "with the losing screen")
	print("  text ", hud.get_node("End/Box/Summary").text.replace("\n", " | "))
	await click(MOUSE_BUTTON_LEFT, Vector2(root.size) / 2)
	check(main.over and current_scene == main, "an immediate click doesn't skip it")
	var shown := Time.get_ticks_msec()
	while Time.get_ticks_msec() - shown < 1100:
		await physics_frame
	await click(MOUSE_BUTTON_LEFT, Vector2(root.size) / 2)
	await frames(10)
	check(is_instance_valid(current_scene) and current_scene != main, "a later click starts a new run")
	adopt(current_scene)
	check(not paused and not hud.get_node("Pause").visible, "straight into play")
	check(site.beacon.health == Beacon.MAX_HEALTH and site.supplies == 20 and squad.workers.size() == 6 and raids.number == 1, "from a clean slate")
	await frames(3)
	check(raids.party().is_empty(), "with no leftover raiders")


func case_raids_keep_growing() -> void:
	raids.enabled = true
	var last := 0
	for i in 9:
		await until(func() -> bool: return raids.phase == Raids.Phase.GATHERING, Raids.FIRST_CALM + 5)
		var smokes := raids.get_children().filter(func(n: Node) -> bool: return n is Smoke)
		check(smokes.size() == (3 if i >= 6 else 2 if i >= 2 else 1), "raid %d shows smoke on %d sides" % [i + 1, smokes.size()])
		var camps := raids.camps
		await until(func() -> bool: return raids.phase == Raids.Phase.FIGHT, 30)
		await physics_frame
		var raiders := raids.party()
		check(raiders.size() > last, "raid %d brings %d raiders" % [i + 1, raiders.size()])
		last = raiders.size()
		check(raiders.all(func(r: Raider) -> bool: return camps.any(func(c: Vector3) -> bool: return r.global_position.distance_to(c) < 7)), "from where the smoke was")
		var brawlers := raiders.filter(func(r: Raider) -> bool: return r.kind == Raider.Kind.BRAWLER)
		check(brawlers[0].max_health == 8 + i + Raids.LATE_TOUGHNESS * maxi(0, i + 1 - Raids.LATE_FROM), "%d of them brawlers, with %d health each" % [brawlers.size(), brawlers[0].max_health])
		for r: Raider in raiders:
			r.take_damage(1000)
		await frames(5)
	check(not main.over, "surviving isn't winning")


func case_red_camp_falling_wins() -> void:
	var camp := site.camps[0]
	check(camp.red and site.red_fires().size() == 1 and site.red_fires()[0] == camp, "the rival starts with one fire")
	camp.take_damage(camp.full_health - 1)
	check(not main.over, "it has to go out completely")
	player.global_position = camp.global_position + Vector3(0, 0.1, 3)
	player.rotation.y = 0
	await frames(3)
	await click(MOUSE_BUTTON_LEFT)
	await frames(3)
	check(main.over and paused, "your own spear can finish it")
	check(hud.get_node("End/Box/Title").text == "You win", "and that wins")
	print("  text ", hud.get_node("End/Box/Summary").text.replace("\n", " | "))


func case_raiders_reach_from_every_side() -> void:
	# Nobody defends. Every camp must have a route to the beacon and attack it.
	for w in squad.workers.duplicate():
		w.take_damage(100)
	for i in world.plan.camps.size():
		var camp := world.walkable_point(world.plan.camps[i])
		site.beacon.health = 200
		var raider := spawn_raider(camp)
		await until(func() -> bool: return site.beacon.health < 200, 30)
		check(site.beacon.health < 200, "side %d reaches the beacon" % i)
		raider.take_damage(100)
		await frames(3)
