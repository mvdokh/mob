extends "res://tests/harness.gd"
## Step 4: the rival spreads, guards its fires, and can be beaten. Uses a real land.
## Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(3)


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
	check(rival.guards_of(site.stronghold).size() == Rival.CAMP_GUARDS, "%d guards at the red camp" % rival.guards_of(site.stronghold).size())
	var goal := rival.next_claim()
	check(goal != null and goal.is_cold(), "it picks a cold fire")
	await frames(90)
	check(rival._settlers().size() == Rival.SETTLERS, "and sends %d settlers" % rival._settlers().size())
	await until(func() -> bool: return goal.red, 80)
	check(goal.red and not goal.is_lit() and site.red_fires().size() == 2, "they light it red")
	check(site.room() == Site.HOME_ROOM, "which gives you nothing")
	await frames(30)
	check(rival._settlers().is_empty() and rival.guards_of(goal).size() == Rival.SETTLERS, "and stay to guard it")
	await frames(60 * 20)
	check(rival.guards_of(goal).size() == Rival.OUTPOST_GUARDS, "until there are %d" % rival.guards_of(goal).size())
	rival.enabled = false
	check(squad.volunteer(goal) == null, "nobody can work at a red fire")
	squad.order_station(goal, [worker(1)] as Array[Worker])
	check(goal.crew.is_empty(), "even if you ask")


func case_rival_leaves_your_side_alone() -> void:
	rival.enabled = true
	await frames(10)
	for i in 12:
		var goal := rival.next_claim()
		if not goal:
			break
		check(goal.global_position.distance_to(site.stronghold.global_position) < goal.global_position.length(), "%d m from home, %d m from the red camp" % [goal.global_position.length(), goal.global_position.distance_to(site.stronghold.global_position)])
		goal.turn_red()
	rival._claim_clock = 0.0
	await frames(5)
	check(rival._settlers().is_empty(), "then it stops spreading")


func case_taking_a_fire() -> void:
	var goal := _nearest_cold()
	goal.turn_red()
	rival.enabled = true
	await frames(10)
	rival.enabled = false
	var army := _army(6, world.walkable_point(goal.global_position.move_toward(Vector3.ZERO, 26.0)))
	var supplies := site.supplies
	squad.order_attack(goal, army)
	await until(func() -> bool: return not goal.red, 40)
	check(goal.is_lit(), "six fighters beat the guards and the fire turns yours")
	check(site.supplies >= supplies and site.room() == Site.HOME_ROOM + Outpost.ROOM, "for free, with room for more people")
	await frames(60 * 14)
	check(army.all(func(w: Variant) -> bool: return not is_instance_valid(w) or w.dead or w.auto), "then they head back to their own work")


func _nearest_cold() -> Outpost:
	return site.nearest_cold_fire(Vector3.ZERO)


func case_guards_answer_the_alarm() -> void:
	rival.enabled = true
	await frames(10)
	rival.enabled = false
	var guards := rival.guards_of(site.stronghold)
	var before := guards.map(func(r: Raider) -> Vector3: return r.global_position)
	await frames(60 * 3)
	for i in guards.size():
		if guards[i].global_position.distance_to(before[i]) > 1.0:
			check(false, "a guard wandered off")
	var bait := _army(1, world.walkable_point(site.stronghold.global_position.move_toward(Vector3.ZERO, 14.0)))[0]
	bait.max_health = 1000
	bait.health = 1000
	guards[0].take_damage(1)
	await frames(60 * 2)
	check(guards.filter(func(r: Raider) -> bool: return r.foe == bait).size() >= 6, "hit one and nearly all come: %d" % guards.filter(func(r: Raider) -> bool: return r.foe == bait).size())
	bait.global_position = world.walkable_point(Vector3(0, 0, 8))
	bait.hold()
	await frames(60 * 14)
	check(guards.all(func(r: Raider) -> bool: return r.global_position.distance_to(r.post) < 2.0), "when they've lost you they go back")


func case_army_beats_the_camp() -> void:
	rival.enabled = true
	await frames(10)
	var army := _army(14, world.walkable_point(site.stronghold.global_position.move_toward(Vector3.ZERO, 34.0)))
	check(guide.is_strong_enough(site.stronghold), "the guide says 14 fighters are enough")
	squad.order_attack(site.stronghold, army)
	await until(func() -> bool: return main.over, 58)
	check(main.over and not site.stronghold.red, "and they are, with %d left" % squad.fighters().size())
	check(hud.get_node("End/Box/Title").text == "You win", "which wins")


func case_raids_come_from_the_red_side() -> void:
	raids.enabled = true
	raids.clock = 0.1
	await frames(20)
	var camp := raids.camps[0]
	var closest := INF
	for other in world.plan.camps:
		closest = minf(closest, other.distance_to(site.stronghold.global_position))
	check(is_equal_approx(camp.distance_to(site.stronghold.global_position), closest), "raids gather on the side facing the red camp")
	raids.number = 5
	var small := raids.strength()
	for o in site.outposts.slice(0, 3):
		o.turn_red()
	check(raids.strength() == small + 3, "each red fire adds a raider: %d against %d" % [raids.strength(), small])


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
	check(rival._settlers().size() == 2, "but it tries again")
	# This time, get there first.
	goal.built = true
	goal._finished()
	await frames(10)
	check(rival._settlers().is_empty() and raids.party().size() == 2, "if you light it first, they attack it")
