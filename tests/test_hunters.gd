extends "res://tests/harness.gd"
## Patrols, and parties that come to take a fire back. Uses a real land.
## Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(5)


func case_patrols_roam() -> void:
	rival.enabled = true
	raids.number = 1
	await frames(60)
	check(rival.patrol_of(site.camps[0]).is_empty(), "nobody patrols before the first raid")
	raids.number = 3
	await frames(60)
	for camp in site.camps:
		check(rival.patrol_of(camp).size() == Rival.PATROL_SIZE, "camp %d sends out %d" % [camp.level + 1, rival.patrol_of(camp).size()])
	var patrol := rival.patrol_of(site.camps[2])
	check(patrol.all(func(r: Raider) -> bool: return r.dozing and not r.visible), "far from everyone they're only moved along")
	var from := patrol[0].global_position
	await frames(60 * 10)
	check(patrol[0].global_position.distance_to(from) > 8.0, "%d m in 10 seconds" % patrol[0].global_position.distance_to(from))
	player.set_physics_process(false)
	player.global_position = world.on_ground(patrol[0].global_position + Vector3(0, 0, 60))
	await frames(40)
	check(patrol.all(func(r: Raider) -> bool: return not r.dozing and r.visible), "come close and they're there")
	player.global_position = world.on_ground(patrol[0].global_position + Vector3(0, 0, 10))
	await frames(30)
	check(patrol.any(func(r: Raider) -> bool: return r.foe == player), "and they come for you")


func case_they_take_fires_back() -> void:
	rival.enabled = true
	rival._claim_clock = INF
	raids.number = 4
	await frames(10)
	var fire: Outpost = null
	for o in site.outposts:  # A cold one with a red one around, but not on top of it.
		if o.is_cold() and site.nearest_red_fire(o.global_position, 200.0) and not site.nearest_red_fire(o.global_position, 60.0):
			fire = o
			break
	check(fire != null, "there's a cold fire near a red one")
	player.set_physics_process(false)
	player.global_position = world.on_ground(fire.global_position + Vector3(0, 0, 70))
	site.supplies = 500
	fire.light()
	check(fire.is_lit() and rival._wanted == fire, "light it, and they want it")
	rival._wanted_clock = 0.5
	await frames(60)
	var party := raids.attackers()
	check(party.size() == rival.retakers() and party.all(func(r: Raider) -> bool: return r.beacon == fire), "%d of them come for it" % party.size())
	check(raids.party().is_empty(), "without it counting as a raid")
	for r: Raider in party:  # Save the walk.
		r.global_position = world.walkable_point(fire.global_position + Vector3(8, 0, 0))
	await until(func() -> bool: return fire.red, 60)
	check(fire.red, "nobody defends it, so they light it red")
	await frames(30)
	check(fire.guard_count() >= party.size() and raids.attackers().is_empty(), "and stay to guard it")


func case_no_revenge_at_first() -> void:
	rival.enabled = true
	rival._claim_clock = INF
	await frames(10)
	site.supplies = 500
	for o in site.outposts:
		if o.is_cold():
			o.light()
	check(rival._wanted == null, "before the first raid they leave your fires alone")
