extends "res://tests/harness.gd"
## Step 3: generated lands, outposts, biome effects and scouting. Uses real lands.
## Run everything with tests/run.sh


## The first forest home whose land has every kind of outpost.
func make_plan() -> WorldPlan:
	for s in 100:
		var plan := WorldPlan.generate(s)
		var kinds := plan.outposts.map(func(o: Dictionary) -> int: return o.biome)
		if plan.home_biome() == WorldPlan.Biome.FOREST and [0, 1, 2, 3].all(func(b: int) -> bool: return b in kinds):
			return plan
	return null


func case_same_seed_same_land() -> void:
	var a := WorldPlan.generate(12)
	var b := WorldPlan.generate(12)
	var c := WorldPlan.generate(13)
	check(a.heights == b.heights and a.biomes == b.biomes and a.outposts == b.outposts and a.camps == b.camps and a.trees == b.trees and a.stations == b.stations, "a seed always gives the same land")
	check(a.heights != c.heights, "another seed gives another land")


func case_seeds_are_fair_1() -> void: _check_seeds(1000, 1030)
func case_seeds_are_fair_2() -> void: _check_seeds(2000, 2030)
func case_seeds_are_fair_3() -> void: _check_seeds(3000, 3030)
func case_seeds_are_fair_4() -> void: _check_seeds(4000, 4030)
func case_seeds_are_fair_5() -> void: _check_seeds(5000, 5030)
func case_seeds_are_fair_6() -> void: _check_seeds(6000, 6030)
func case_seeds_are_fair_7() -> void: _check_seeds(7000, 7030)
func case_seeds_are_fair_8() -> void: _check_seeds(8000, 8030)


func _check_seeds(from: int, to: int) -> void:
	var unfair: Array[int] = []
	var missing: Array[int] = []
	var overlapping: Array[int] = []
	var fewest_huts := 99
	for s in range(from, to):
		var plan := WorldPlan.generate(s)
		if not plan.problems().is_empty():
			unfair.append(s)
		if plan.stations.size() < (9 if plan.home_biome() == WorldPlan.Biome.PLAINS else 8):
			missing.append(s)
		for i in plan.stations.size():
			for j in i:
				if plan.stations[i].at.distance_to(plan.stations[j].at) < 4.0:
					overlapping.append(s)
			if plan.huts.any(func(h: Vector3) -> bool: return h.distance_to(plan.stations[i].at) < 3.5):
				overlapping.append(s)
		if plan.rivals.any(func(at: Vector3) -> bool: return at.length() < WorldPlan.RIVAL_NEAREST - 1.0):
			unfair.append(s)
		fewest_huts = mini(fewest_huts, plan.huts.size())
	check(unfair.is_empty(), "%d lands are all fair %s" % [to - from, unfair])
	check(missing.is_empty(), "every home has all its stations %s" % [missing])
	check(overlapping.is_empty(), "no stations or huts overlap %s" % [overlapping])
	check(fewest_huts >= 4, "every village has room for at least %d huts" % fewest_huts)


## The plan says every site and camp can be walked to. Check the real navigation mesh agrees.
func case_routes_1() -> void: await _check_routes([1, 2, 3, 5])
func case_routes_2() -> void: await _check_routes([6, 7, 8, 9])
func case_routes_3() -> void: await _check_routes([10, 11, 13, 14])
func case_routes_4() -> void: await _check_routes([20, 21, 22, 23, 24])
func case_routes_5() -> void: await _check_routes([30, 31, 32, 33, 34])


func _check_routes(seeds: Array) -> void:
	for s: int in seeds:
		await _load_land(s)
		var home := world.walkable_point(Vector3(0, 0, 6))
		var map := world.get_world_3d().navigation_map
		var broken: PackedStringArray = []
		for o in site.outposts:
			if not _arrives(_route(map, home, o.entry_point()), o.entry_point()):
				broken.append("%s at %s" % [o.title, o.global_position.round()])
		for camp in site.camps:
			for inside: Vector3 in [Vector3(2.4, 0, 0), Vector3(-2.4, 0, 0), Vector3(0, 0, 2.4), Vector3(0, 0, -2.4)]:
				var goal := world.walkable_point(camp.global_position + inside)
				if goal.distance_to(camp.global_position) > 4.0 or not _arrives(_route(map, home, goal), goal):
					broken.append("%s at %s" % [camp.title, camp.global_position.round()])
		for camp in world.plan.camps:
			if not _arrives(_route(map, world.walkable_point(camp), home), home):
				broken.append("camp at %s" % camp.round())
		check(broken.is_empty(), "seed %d: %d outposts, the red camps and %d gathering places can all be walked %s" % [s, site.outposts.size(), world.plan.camps.size(), broken])


## Anyone can end up anywhere, so there has to be a way home from all of it, clifftops too.
func case_no_place_is_a_trap_1() -> void: await _check_ways_home([4, 7, 21])
func case_no_place_is_a_trap_2() -> void: await _check_ways_home([25, 26, 27])


func _check_ways_home(seeds: Array) -> void:
	for s: int in seeds:
		await _load_land(s)
		var home := world.walkable_point(Vector3(0, 0, 6))
		var map := world.get_world_3d().navigation_map
		var traps: Array[Vector3] = []
		for i in 400:
			var at := Vector3(randf_range(-650, 650), 0, randf_range(-650, 650))
			var stands := world.walkable_point(at)
			if not _arrives(_route(map, stands, home), home):
				traps.append(stands.round())
		check(traps.is_empty(), "seed %d: you can walk home from all of 400 places %s" % [s, traps.slice(0, 5)])


func case_getting_unwedged() -> void:
	site.beacon.health = 9999
	var raider := spawn_raider(world.walkable_point(Vector3(60, 0, 30)))
	raider.toughen(9999)
	await frames(60)
	var held := raider.global_position
	for i in 60 * 9:  # Held in place, as if wedged between two rocks.
		raider.global_position = held
		await physics_frame
	check(raider.global_position.distance_to(held) < 0.5, "it waits a while")
	for i in 60 * 3:
		if raider.global_position.distance_to(held) > 1.0:
			break
		raider.global_position = held
		await physics_frame
	check(raider.global_position.distance_to(held) > 1.0, "then steps out, %.1f m" % raider.global_position.distance_to(held))
	await frames(60 * 4)
	check(raider.global_position.distance_to(held) > 5.0, "and walks on")


## The same search people and raiders use, with no limit on how far it looks.
func _route(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = from
	query.target_position = to
	query.path_search_max_polygons = worker(1)._agent.path_search_max_polygons
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	return result.path


func _arrives(path: PackedVector3Array, goal: Vector3) -> bool:
	return not path.is_empty() and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 1.5


func _load_land(s: int) -> void:
	World.next_plan = WorldPlan.generate(s)
	main.restart(false)
	await frames(8)
	adopt(current_scene)
	await frames(4)


func _nearest_outpost(biome := -1) -> Outpost:
	var best: Outpost = null
	for o in site.outposts:
		if (biome == -1 or o.biome == biome) and (not best or o.global_position.length() < best.global_position.length()):
			best = o
	return best


## A route on the map isn't enough: raiders and workers have to get through on foot.
func case_everyone_arrives_1() -> void: await _check_walks([1, 2, 3])
func case_everyone_arrives_2() -> void: await _check_walks([4, 5, 6])
func case_everyone_arrives_3() -> void: await _check_walks([7, 8, 9])
func case_everyone_arrives_4() -> void: await _check_walks([10, 11, 12])
func case_everyone_arrives_5() -> void: await _check_walks([13, 14, 15])
func case_everyone_arrives_6() -> void: await _check_walks([16, 17, 18])


func _check_walks(seeds: Array) -> void:
	for s: int in seeds:
		await _load_land(s)
		site.supplies = 1000
		var goals := site.outposts.filter(func(o: Outpost) -> bool: return o.is_cold())  # Red has already lit a few.
		goals.sort_custom(func(a: Outpost, b: Outpost) -> bool: return a.global_position.length() < b.global_position.length())
		goals = goals.slice(0, 5)
		for i in goals.size():
			await select([i + 1])
			squad.order_station(goals[i])
		await select([6])
		squad.order_go(site.camps[0].entry_point())
		await until(func() -> bool: return goals.all(func(o: Outpost) -> bool: return o.is_lit()), 150)
		var cold := goals.filter(func(o: Outpost) -> bool: return not o.is_lit()).map(func(o: Outpost) -> Vector3: return o.global_position.round())
		check(cold.is_empty(), "seed %d: workers reach and light the %d nearest outposts %s" % [s, goals.size(), cold])
		await until(func() -> bool: return worker(6).order == Worker.Order.HOLD, 100)
		check(worker(6).global_position.distance_to(site.camps[0].global_position) < 5.0, "seed %d: someone gets to the red camp, %d m away" % [s, site.camps[0].global_position.length()])

		# Put the outposts out, so that raiders walk all the way home, and clear the way.
		for o: Outpost in goals:
			o.take_damage(1000)
		for w in squad.workers.duplicate():
			w.take_damage(100)
		site.beacon.set_process(false)
		var walkers := {}
		for camp in world.plan.camps:
			walkers[spawn_raider(world.walkable_point(camp) + Vector3.UP * 0.3)] = camp
		var arrived := func(r: Raider) -> bool: return r.global_position.length() < 5.0
		for i in 60 * 70:
			await physics_frame
			site.beacon.health = Beacon.MAX_HEALTH
			if walkers.keys().all(arrived):
				break
		var lost := walkers.keys().filter(func(r: Raider) -> bool: return not arrived.call(r)).map(func(r: Raider) -> String: return "from %s, now at %s" % [walkers[r].round(), r.global_position.round()])
		check(lost.is_empty(), "seed %d: raiders from all %d camps get here %s" % [s, walkers.size(), lost])


func case_walk_out_and_light() -> void:
	# A real walk over real hills, by a real worker.
	var outpost := _nearest_outpost()
	var w := worker(1)
	await select([1])
	squad.order_station(outpost)
	var worst := 0.0
	var seconds := 0
	while not outpost.is_lit() and seconds < 90:
		for i in 60:
			await physics_frame
			worst = maxf(worst, absf(w.global_position.y - world.on_ground(w.global_position).y))
		seconds += 1
	check(w.global_position.distance_to(outpost.global_position) < 4.0, "the worker really is there, %.1f m from the fire" % w.global_position.distance_to(outpost.global_position))
	check(seconds > outpost.global_position.length() / 7.0, "and it took a believable time")
	check(outpost.is_lit(), "a worker walks %d m and lights the %s in %d s" % [outpost.global_position.length(), outpost.title.to_lower(), seconds])
	check(worst < 0.6, "feet stay on the ground the whole way, worst %.2f m" % worst)
	check(site.supplies < 20, "it costs supplies, %d left" % site.supplies)
	check(w.auto, "and the worker is free again")
	var before := site.supplies
	await frames(60 * 17)
	check(site.supplies > before, "a lit outpost sends supplies: %d in 17 s" % (site.supplies - before))


func _light(outpost: Outpost) -> void:
	outpost.built = true
	outpost._finished()
	outpost._rebuild_look()


func case_perks() -> void:
	check(world.plan.home_biome() == WorldPlan.Biome.FOREST, "this home is in a forest")
	check(site.get_node("Tower1").price() == 12, "so a 20 tower costs 12")
	var fighter := worker(2)
	fighter.arm()
	await frames(2)
	var blunt := fighter.damage
	_light(_nearest_outpost(WorldPlan.Biome.HIGHLANDS))
	await frames(2)
	check(fighter.damage > blunt, "a quarry sharpens spears: %d against %d" % [fighter.damage, blunt])
	var w := worker(1)
	w.global_position = world.walkable_point(Vector3(0, 0, 40))  # Away from the warmth of your fire.
	w.hold()
	w.health = 1
	await frames(60 * 12)
	var plain := w.health
	_light(_nearest_outpost(WorldPlan.Biome.MARSH))
	w.health = 1
	w._unhurt_time = 0.0
	await frames(60 * 12)
	check(w.health > plain, "herbs heal faster: %d against %d in 12 s" % [w.health, plain])


func case_fires_house_people() -> void:
	site.supplies = 10000
	for i in 50:
		commander.add_person(true)
	check(squad.workers.size() == Site.HOME_ROOM and site.room() == Site.HOME_ROOM, "home has room for %d" % squad.workers.size())
	for o in site.outposts:
		_light(o)
	await frames(2)
	check(site.room() == mini(Squad.MAX_PEOPLE, Site.HOME_ROOM + Outpost.ROOM * site.outposts.size()), "%d fires make room for %d" % [site.outposts.size(), site.room()])
	for i in 70:
		commander.add_person(true)
	check(squad.workers.size() == site.room(), "and they all fit: %d people" % squad.workers.size())
	var huts := site._huts.filter(func(h: Node3D) -> bool: return h.visible)
	check(huts.size() == site._huts.size(), "the village has grown to %d huts" % huts.size())
	for o in site.outposts:
		o.take_damage(1000)
	await frames(3)
	check(site.room() == Site.HOME_ROOM and squad.workers.size() > Site.HOME_ROOM, "nobody leaves when fires go out, there's just no room for new people")


func case_ground_changes_speed() -> void:
	var speeds := {}
	for i in range(0, world.plan.heights.size(), 7):
		if world.plan.steps[i] < 0:
			continue
		var at := world.plan.point(i)
		speeds["road" if world.plan.road_at(at.x, at.z) else WorldPlan.BIOME_NAMES[world.biome_at(at)]] = world.speed_at(at)
	check(speeds.size() == 5, "this land has every kind of ground")
	check(speeds.road > speeds.plains and speeds.plains > speeds.forest and speeds.forest > speeds.marsh, "roads are fastest, marsh slowest: %s" % str(speeds))


func case_nobody_of_yours_gets_slower() -> void:
	var w := worker(1)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var speeds := {}
	for biome in 4:
		var at := _flat_spot_in(biome)
		if at == Vector3.INF:
			continue
		player.global_position = at + Vector3.UP * 0.1
		await frames(30)
		speeds[WorldPlan.BIOME_NAMES[biome]] = snappedf(Vector2(player.velocity.x, player.velocity.z).length(), 0.1)
		w.global_position = at
		check(w._ground_speed() >= 1.0, "your people don't slow down in %s" % WorldPlan.BIOME_NAMES[biome])
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(speeds.size() >= 3 and speeds.values().min() == speeds.values().max(), "you run just as fast everywhere: %s" % str(speeds))


## Somewhere with ten level meters in every direction.
func _flat_spot_in(biome: int) -> Vector3:
	for i in range(0, world.plan.heights.size(), 3):
		if world.plan.steps[i] < 0 or world.plan.biomes[i] != biome:
			continue
		var at := world.plan.point(i)
		var is_level := true
		for turn in 8:
			is_level = is_level and world.is_open(at, at + Vector3.FORWARD.rotated(Vector3.UP, turn * PI / 4.0) * 10.0)
		if is_level:
			return at
	return Vector3.INF


func case_eighty_followers() -> void:
	await _load_land(4)
	while squad.workers.size() < 80:
		squad.settle(Vector3(randf_range(-9, 9), 0, randf_range(4, 14)))
	await frames(30)
	squad.order_follow(squad.workers.duplicate())
	var way := _route(world.get_world_3d().navigation_map, player.global_position, world.walkable_point(site.camps[0].global_position))
	player.set_physics_process(false)
	var next := 1
	var farthest := 0.0
	for f in 60 * 12:  # Run along the way there at full speed.
		var left := 9.0 / 60.0
		while left > 0.0 and next < way.size():
			var to := (way[next] - player.global_position) * Vector3(1, 0, 1)
			var step := minf(left, to.length())
			player.global_position = world.on_ground(player.global_position + to.normalized() * step)
			left -= maxf(step, 0.001)
			if to.length() <= step + 0.001:
				next += 1
		await physics_frame
		if f > 60 * 4 and f % 30 == 0:
			for w in squad.workers:
				farthest = maxf(farthest, w.global_position.distance_to(player.global_position))
	check(farthest < 60.0, "nobody is ever left behind, farthest %.0f m" % farthest)
	await frames(60 * 6)
	farthest = squad.workers.map(func(w: Worker) -> float: return w.global_position.distance_to(player.global_position)).max()
	check(farthest < 45.0, "everyone gathers when you stop, farthest %.0f m" % farthest)


func case_raiders_take_outposts_on_the_way() -> void:
	for w in squad.workers.duplicate():
		w.take_damage(100)
	var outpost := _nearest_outpost()
	_light(outpost)
	var raider := spawn_raider(world.walkable_point(outpost.global_position * 1.15) + Vector3.UP * 0.3)
	await until(func() -> bool: return outpost.health < outpost.full_health, 40)
	check(site.beacon.health == Beacon.MAX_HEALTH and outpost.health < outpost.full_health, "raiders hit the nearest fire first")
	await until(func() -> bool: return not outpost.is_lit(), 60)
	check(not outpost.is_lit() and not main.over, "it goes dark, but that doesn't end the run")
	await until(func() -> bool: return site.beacon.health < Beacon.MAX_HEALTH, 90)
	check(site.beacon.health < Beacon.MAX_HEALTH, "then they come for home")
	raider.take_damage(100)


func case_marsh_hides_people() -> void:
	var marsh := Vector3.INF
	var plains := Vector3.INF
	for i in world.plan.heights.size():
		if world.plan.steps[i] < 0:
			continue
		var at := world.plan.point(i)
		if at.length() < 60:
			continue
		if world.biome_at(at) == WorldPlan.Biome.MARSH:
			marsh = at
		elif world.biome_at(at) == WorldPlan.Biome.PLAINS:
			plains = at
	for spot: Vector3 in [marsh, plains]:
		var w := worker(1)
		w.global_position = world.on_ground(spot)
		var raider := spawn_raider(world.on_ground(spot + Vector3(4, 0, 0)))
		raider._choose_foe()
		if spot == marsh:
			check(raider.foe != w, "a raider 4 m away misses someone in a marsh")
		else:
			check(raider.foe == w, "but not on open ground")
		raider.queue_free()
		await frames(2)


func case_scouting() -> void:
	var scout: Scout = main.get_node("Scout")
	var outpost := _nearest_outpost()
	for o in site.outposts:
		o.known = false
	player.set_physics_process(false)
	player.global_position = outpost.global_position + Vector3(0, 0.5, 30)
	await frames(30)
	check(outpost.known, "being close finds an outpost")
	var seen := 0
	var hidden := 0
	for o in site.outposts:
		for i in 12:
			var angle := TAU * i / 12.0
			player.global_position = world.on_ground(o.global_position + Vector3(sin(angle), 0, cos(angle)) * 110.0) + Vector3.UP * 0.1
			aim_at(o.global_position + Vector3.UP * 7.5)
			await physics_frame
			if scout.can_see(o):
				seen += 1
			else:
				hidden += 1
	check(seen > 10 and hidden > 10, "from 110 m, the land decides: seen from %d spots, hidden from %d" % [seen, hidden])
	aim_at(outpost.global_position + Vector3.UP * 7.5)
	player.global_position = outpost.global_position + Vector3(0, 0.5, 90)
	player.rotation.y = PI  # Looking away.
	await frames(2)
	check(not scout.can_see(outpost), "you have to be looking")


func case_player_cannot_leave_island() -> void:
	var deepest := -INF
	var waded := 0
	for turn in 8:
		var angle := TAU * turn / 8.0
		var out := Vector3(-sin(angle), 0, -cos(angle))  # The way you face at this rotation.
		var shore := 0.0
		for r in range(20, 480, 2):
			if world.on_ground(out * r).y > world.plan.sea_level:
				shore = r
		player.global_position = world.on_ground(out * (shore - 6.0)) + Vector3.UP * 0.3
		player.rotation.y = angle
		key(KEY_W, true)
		key(KEY_SHIFT, true)
		var here := -INF
		for i in 60 * 8:
			await physics_frame
			here = maxf(here, world.plan.sea_level - player.global_position.y)
		key(KEY_W, false)
		key(KEY_SHIFT, false)
		waded += 1 if here > 0.1 else 0
		deepest = maxf(deepest, here)
		if player.global_position.y < world.on_ground(player.global_position).y - 0.3:
			check(false, "doesn't fall through the ground at %s" % player.global_position)
	check(waded >= 3, "you can wade in from %d of 8 shores, the rest are cliffs" % waded)
	check(deepest < World.WADE_DEPTH + 0.3, "but never past your chest: %.2f m at most" % deepest)


func case_retry_same_land() -> void:
	var before := world.plan.land_seed
	main.finish(false)
	check("Land %d" % before in hud.get_node("End/Box/Summary").text, "the ending names the land")
	var shown := Time.get_ticks_msec()
	while Time.get_ticks_msec() - shown < 1100:
		await physics_frame
	await tap(KEY_R)
	check(hud.has_node("Loading"), "it says it's loading")
	await frames(12)
	adopt(current_scene)
	check(not paused and world.plan.land_seed == before and site.supplies == 20, "R starts the same land over")
	main.finish(false)
	shown = Time.get_ticks_msec()
	while Time.get_ticks_msec() - shown < 1100:
		await physics_frame
	await click(MOUSE_BUTTON_LEFT, Vector2(root.size) / 2)
	await frames(12)
	adopt(current_scene)
	check(not paused and world.plan.land_seed != before, "a click starts a different one")
