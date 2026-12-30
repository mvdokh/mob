extends "res://tests/harness.gd"
## Step 4: the rival spreads, guards its fires, and can be beaten. Uses a real land.
## Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(5)  # Their camp is on open plains, where nobody can hide.


## The nearest one.
func _camp() -> Stronghold:
	return site.camps[0]


## Close enough for its guards to be out, and too far to bother them.
func _watch_from_afar(camp: Stronghold) -> void:
	player.set_physics_process(false)
	player.global_position = world.on_ground(on_the_way(camp.global_position, 90.0))


func _army(count: int, at: Vector3) -> Array[Worker]:
	var army: Array[Worker] = []
	for i in count:
		var w := squad.settle(at + Vector3(i % 4 - 1.5, 0, floorf(i / 4.0)) * 1.5)
		w.arm()
		army.append(w)
	return army


func case_rival_spreads() -> void:
	rival.enabled = true
	rival._claim_clock = 1.0
	await frames(10)
	check(site.camps.map(func(c: Stronghold) -> int: return c.guard_count()) == Stronghold.GUARDS, "the camps have %s guards" % [site.camps.map(func(c: Stronghold) -> int: return c.guard_count())])
	var reds := site.red_fires().size()
	check(reds > site.camps.size() + 3, "and %d fires between them" % (reds - site.camps.size()))
	var goal := rival.next_claim()
	check(goal != null and goal.is_cold(), "it picks a cold fire")
	await frames(90)
	check(rival._settlers().size() == Rival.SETTLERS, "and sends %d settlers" % rival._settlers().size())
	await until(func() -> bool: return goal.red, 80)
	check(goal.red and not goal.is_lit() and site.red_fires().size() == reds + 1, "they light it red")
	check(site.room() == Site.HOME_ROOM, "which gives you nothing")
	await frames(30)
	check(rival._settlers().is_empty() and goal.guard_count() == Rival.SETTLERS, "and stay to guard it")
	await frames(60 * 20)
	check(goal.guard_count() == Rival.OUTPOST_GUARDS, "until there are %d" % goal.guard_count())
	rival.enabled = false
	check(squad.volunteer(goal) == null, "nobody can work at a red fire")
	squad.order_station(goal, [worker(1)] as Array[Worker])
	check(goal.crew.is_empty(), "even if you ask")


func case_rival_leaves_your_side_alone() -> void:
	rival.enabled = true
	await frames(10)
	for i in 60:
		var goal := rival.next_claim()
		if not goal:
			break
		var away := goal.global_position.distance_to(site.nearest_camp(goal.global_position).global_position)
		if away > goal.global_position.length():
			check(false, "%d m from home, %d m from a red camp" % [goal.global_position.length(), away])
		goal.turn_red()
	check(rival.next_claim() == null and site.outposts.any(func(o: Outpost) -> bool: return o.is_cold()), "it leaves %d fires near you alone" % site.outposts.filter(func(o: Outpost) -> bool: return o.is_cold()).size())
	rival._claim_clock = 0.0
	await frames(5)
	check(rival._settlers().is_empty(), "then it stops spreading")


func case_taking_a_fire() -> void:
	var goal := _nearest_cold()
	goal.turn_red()
	rival.enabled = true
	await frames(10)
	rival.enabled = false
	var home := site.room()
	var army := _army(6, world.walkable_point(goal.global_position.move_toward(Vector3.ZERO, 26.0)))
	var supplies := site.supplies
	squad.order_attack(goal, army)
	await until(func() -> bool: return not goal.red, 40)
	check(goal.is_lit(), "six fighters beat the guards and the fire turns yours")
	check(site.supplies >= supplies and site.room() == home + Outpost.ROOM, "for free, with room for more people")
	await frames(60 * 14)
	check(army.all(func(w: Variant) -> bool: return not is_instance_valid(w) or w.dead or w.auto), "then they head back to their own work")


func _nearest_cold() -> Outpost:
	return site.nearest_cold_fire(Vector3.ZERO)


func case_guards_answer_the_alarm() -> void:
	rival.enabled = true
	_watch_from_afar(_camp())
	await frames(60)
	rival.enabled = false
	var guards := rival.guards_of(_camp())
	var before := guards.map(func(r: Raider) -> Vector3: return r.global_position)
	await frames(60 * 3)
	for i in guards.size():
		if guards[i].global_position.distance_to(before[i]) > 1.0:
			check(false, "a guard wandered off")
	var bait := _army(1, on_the_way(_camp().global_position, 14.0))[0]
	bait.max_health = 1000
	bait.health = 1000
	guards[0].take_damage(1)
	await frames(60 * 2)
	check(guards.filter(func(r: Raider) -> bool: return r.foe == bait).size() >= 6, "hit one and nearly all come: %d" % guards.filter(func(r: Raider) -> bool: return r.foe == bait).size())
	bait.global_position = world.walkable_point(Vector3(0, 0, 8))
	bait.hold()
	await frames(60 * 14)
	check(guards.all(func(r: Raider) -> bool: return r.global_position.distance_to(r.post) < 2.0), "when they've lost you they go back")


func case_army_beats_camp_1() -> void: await _army_beats(0)
func case_army_beats_camp_2() -> void: await _army_beats(1)
func case_army_beats_camp_3() -> void: await _army_beats(2)
func case_army_beats_the_fort() -> void: await _army_beats(3)


## As many fighters as the game says you need.
func _army_beats(number: int) -> void:
	var camp := site.camps[number]
	rival.enabled = true
	await frames(10)
	for w in people:
		w.global_position = world.walkable_point(w.global_position)
	var army := _army(camp.fighters_needed(), on_the_way(camp.global_position, 38.0))
	check(guide.is_strong_enough(camp), "the guide says %d fighters are enough" % army.size())
	for w in army:
		w.attack(camp)
	await until(func() -> bool: return not camp.red, 58)
	check(not camp.red and camp.is_lit(), "and they are, with %d left" % squad.fighters().size())
	check(not main.over and site.room() == Site.HOME_ROOM + Stronghold.CAMP_ROOM, "the camp is yours to live in, and there are %d to go" % site.red_camps().size())


func case_beating_a_camp() -> void:
	rival.enabled = true
	raids.enabled = true
	await frames(10)
	var its_own := site.outposts.filter(func(o: Outpost) -> bool: return o.red and rival._camp_of(o) == site.camps[1])
	var others := site.outposts.filter(func(o: Outpost) -> bool: return o.red and rival._camp_of(o) != site.camps[1])
	check(its_own.size() >= 1 and others.size() >= 1, "the second camp has %d fires of its own" % its_own.size())
	raids.phase = Raids.Phase.GATHERING
	raids.number = 8
	var before := raids.strength()
	site.camps[1].take_damage(10000)
	await frames(3)
	check(its_own.all(func(o: Outpost) -> bool: return o.is_cold()), "they go out with it")
	check(others.all(func(o: Outpost) -> bool: return o.red), "the other camps' fires stay")
	check(raids.phase == Raids.Phase.CALM and raids.clock > Rival.QUIET_AFTER_CAMP - 2.0, "the raid is called off, for %d s" % raids.clock)
	check(raids.strength() < before, "and the next is smaller: %d instead of %d" % [raids.strength(), before])
	check(not main.over, "but there are three more")
	for i in [0, 2, 3]:
		site.camps[i].take_damage(10000)
	await frames(3)
	check(main.over and hud.get_node("End/Box/Title").text == "You win", "beating them all wins")


func case_last_raider_is_pointed_out() -> void:
	for o in site.outposts:
		o.turn_red()
	raids.phase = Raids.Phase.FIGHT
	var raider := raids.spawn(Vector3(0, 0, 60))
	raider.set_physics_process(false)
	raider.beacon = site.beacon
	site.supplies = 0
	guide.update()
	check(guide.text == "Defend" and Vector2(guide.at.x, guide.at.z).distance_to(Vector2(raider.global_position.x, raider.global_position.z)) < 0.1, "even one that isn't close to anything: %s at %s" % [guide.text, guide.at.round()])


func case_leftover_guards_run_off() -> void:
	rival.enabled = true
	var fire: Outpost = site.outposts.filter(func(o: Outpost) -> bool: return o.red or o.is_cold())[0]
	await frames(5)
	fire.turn_red()
	player.set_physics_process(false)
	player.health = 1000
	player.global_position = world.on_ground(fire.global_position + Vector3(60, 0, 0))
	await frames(90)
	var guards := rival.guards_of(fire)
	check(guards.size() == Rival.OUTPOST_GUARDS, "%d guards" % guards.size())
	player.global_position = world.on_ground(fire.global_position + Vector3(12, 0, 0))
	fire.take_damage(1000)
	await frames(60)
	check(raids.party().size() == guards.size(), "take their fire and they come for you")
	player.global_position = Vector3(0, 0.1, 7)
	await frames(60)
	check(raids.party().is_empty() and fire.is_lit(), "but once you've gone, they don't stay to put it out")


func case_guards_only_show_up_when_someone_is_near() -> void:
	rival.enabled = true
	await frames(60)
	var far := site.camps[3]
	check(rival.guards_of(far).is_empty() and far.guard_count() == Stronghold.GUARDS[3], "far away they're only a number: %d" % far.guard_count())
	player.set_physics_process(false)
	player.health = 1000
	player.global_position = world.on_ground(far.global_position + Vector3(120, 0, 0))
	await frames(90)
	check(rival.guards_of(far).size() == Stronghold.GUARDS[3] and far.asleep == 0, "come closer and %d are really there" % rival.guards_of(far).size())
	rival.guards_of(far)[0].take_damage(1000)
	player.global_position = Vector3(0, 0.1, 7)
	await frames(60)
	check(rival.guards_of(far).is_empty() and far.guard_count() == Stronghold.GUARDS[3] - 1, "leave, and they remember who's gone: %d" % far.guard_count())
	check(far.fighters_needed() == mini(Stronghold.GUARDS[3] - 1 + Outpost.MARGIN + 4, Outpost.ENOUGH), "so you still know what to bring")


func case_raids_come_from_the_red_side() -> void:
	raids.enabled = true
	raids.clock = 0.1
	await frames(20)
	var camp := raids.camps[0]
	var closest := INF
	for other in world.plan.camps:
		for red in site.camps:
			closest = minf(closest, other.distance_to(red.global_position))
	check(is_equal_approx(camp.distance_to(site.nearest_camp(camp).global_position), closest), "raids gather on the side facing a red camp")
	raids.number = 5
	var small := raids.strength()
	for o in site.outposts.slice(0, 4):
		o.turn_red()
	check(raids.strength() == small + 2, "every two red fires add a raider: %d against %d" % [raids.strength(), small])


func case_beaten_settlers_try_again() -> void:
	rival.enabled = true
	rival._claim_clock = 0.1
	await frames(20)
	var goal := rival.next_claim()
	for r: Raider in rival._settlers():
		r.take_damage(100)
	await frames(60 * 5)
	check(not goal.red and rival._settlers().is_empty(), "stopping the settlers stops the fire")
	rival._claim_clock = 0.1
	await frames(20)
	check(rival._settlers().size() == Rival.SETTLERS, "but it tries again")
	# This time, get there first.
	goal.built = true
	goal._finished()
	await frames(10)
	check(rival._settlers().is_empty() and raids.party().size() == Rival.SETTLERS, "if you light it first, they attack it")


func case_alarmed_guards_see_into_the_marsh() -> void:
	rival.enabled = true
	_watch_from_afar(_camp())
	await frames(60)
	rival.enabled = false
	var spot := on_the_way(_camp().global_position, 20.0)
	world.plan.biomes.fill(WorldPlan.Biome.MARSH)
	var guards := rival.guards_of(_camp())
	var w := _army(1, spot)[0]
	w.max_health = 1000
	w.health = 1000
	await frames(60)
	check(guards.all(func(r: Raider) -> bool: return r.foe == null), "in a marsh nobody sees you coming")
	guards[0].take_damage(1)
	await frames(60)
	check(guards.filter(func(r: Raider) -> bool: return r.foe == w).size() >= 6, "until you hit someone: %d come" % guards.filter(func(r: Raider) -> bool: return r.foe == w).size())
