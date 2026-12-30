extends "res://tests/harness.gd"
## Step 5: houses to walk into, the tools and guns in them, and people who help themselves.
## Uses a real land. Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	return WorldPlan.generate(4)


func _house_with(item: int) -> Building:
	for house in site.buildings:
		if item in house.loot:
			return house
	return null


func _pickup(item: int) -> Pickup:
	for pickup: Pickup in get_nodes_in_group(&"pickups"):
		if pickup.item == item:
			return pickup
	return null


func _give(item: int) -> void:
	player.owned.append(item)
	player.hold(item)
	await frames(20)


## An open spot near home to shoot from, and a raider this far away with nothing between.
func _shooting_range(meters: float) -> Raider:
	for w in squad.workers.duplicate():
		w.take_damage(100)
	for turn in 24:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 24.0)
		var from := world.walkable_point(way * 24.0) + Vector3.UP * 0.1
		var to := world.walkable_point(way * (24.0 + meters)) + Vector3.UP * 0.1
		var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.6, to + Vector3.UP, World.LAYER | World.PROP_LAYER | Station.SOLID_LAYER)
		if absf(from.distance_to(to) - meters) < 3.0 and root.world_3d.direct_space_state.intersect_ray(query).is_empty():
			player.global_position = from
			await frames(3)
			var raider := spawn_raider(to)
			raider.set_physics_process(false)
			await frames(3)
			aim_at(raider.aim_center())
			await frames(2)
			return raider
	check(false, "found somewhere to shoot")
	return null


func case_houses_hold_everything() -> void:
	for s in [1, 2, 3]:
		var plan := WorldPlan.generate(s)
		var all := []
		for house in plan.buildings:
			all.append_array(house.loot)
		check(Items.TREASURES.all(func(i: int) -> bool: return i in all), "land %d: one of everything in %d houses" % [s, plan.buildings.size()])
		check(all.count(Items.Kind.RIFLES) == 3, "land %d: three crates of rifles" % s)
		check(plan.outposts.size() >= 15, "land %d: %d campsites" % [s, plan.outposts.size()])
	var nearest := site.nearest_gift(Vector3.ZERO)
	check(Items.Kind.PISTOL in nearest.loot, "the closest gift is the pistol, %d m from home" % nearest.global_position.length())


func case_walk_in_and_take_it() -> void:
	var house := _house_with(Items.Kind.PISTOL)
	player.global_position = house.entry_point() + Vector3.UP * 0.1
	aim_at(house.inside(Vector3(0, 1.5, 0)))
	await frames(3)
	key(KEY_W, true)
	await frames(45)
	key(KEY_W, false)
	await frames(10)
	var at := (player.global_position - house.global_position).rotated(Vector3.UP, -house.turn)
	check(absf(at.x) < Building.SHAPES[house.kind].x / 2.0 and absf(at.z) < Building.SHAPES[house.kind].z / 2.0, "W walks you through the door, to %s" % at.snappedf(0.1))
	var pistol := _pickup(Items.Kind.PISTOL)
	player.global_position = pistol.global_position.lerp(house.inside(Vector3(0.2, 0, 0.2)), 0.5)
	player.global_position.y = house.global_position.y + 0.2
	aim_at(pistol.global_position)
	await frames(4)
	check("Pistol" in hud.get_node("Play/Aim").text, "it says what it is: %s" % hud.get_node("Play/Aim").text.replace("\n", " / "))
	await click(MOUSE_BUTTON_LEFT)
	check(Items.Kind.PISTOL in player.owned and player.tool == Items.Kind.PISTOL, "a click puts it in your hands")
	check(player.bullets > 0, "with %d bullets" % player.bullets)
	check(not Items.Kind.PISTOL in house.loot and _pickup(Items.Kind.PISTOL) == null, "and it's gone from the house")


func case_switching_tools() -> void:
	player.owned.append_array([Items.Kind.AXE, Items.Kind.RIFLE])
	await tap(KEY_2)
	check(player.tool == Items.Kind.AXE, "2 is the axe")
	await tap(KEY_7)
	check(player.tool == Items.Kind.RIFLE, "7 is the rifle")
	await tap(KEY_8)
	check(player.tool == Items.Kind.RIFLE, "8 does nothing until you find a shotgun")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	check(player.tool == Items.Kind.SPEAR, "the wheel goes round to the spear")
	await click(MOUSE_BUTTON_WHEEL_UP)
	check(player.tool == Items.Kind.RIFLE, "and back")


func case_pistol_hits_from_afar() -> void:
	var raider := await _shooting_range(25.0)
	await _give(Items.Kind.PISTOL)
	player.bullets = 2
	check(player.raider_in_sight(), "the crosshair knows it's a hit")
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == raider.max_health - 5 and player.bullets == 1, "one bullet, %d health left" % raider.health)
	await frames(40)
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(40)
	aim_at(raider.aim_center())
	var before := raider.health
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == before and player.bullets == 0, "no bullets, no shot")
	check(hud.get_node("Play/Message").text == "No bullets", "and it says so")
	player.global_position = site.get_node("Armory").global_position + Vector3(0, 0.3, 3)
	await frames(60 * 20)
	check(player.bullets == 12, "the armory fills you up to %d" % player.bullets)


func case_rifle_shotgun_and_bow() -> void:
	var raider := await _shooting_range(40.0)
	raider.max_health = 100
	raider.health = 100
	await _give(Items.Kind.RIFLE)
	player.bullets = 10
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == 86, "a rifle hits hard at 40 m: %d of 100 left" % raider.health)
	await _give(Items.Kind.BOW)
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == 81 and player.bullets == 9, "a bow hits too, and needs no bullets")
	await _give(Items.Kind.SHOTGUN)
	aim_at(raider.aim_center())
	player.raider_in_sight()
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == 81, "a shotgun doesn't reach that far")
	player.global_position = raider.global_position + (player.global_position - raider.global_position).normalized() * 5.0 + Vector3.UP * 0.1
	await frames(70)
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health <= 81 - 12, "but up close it hurts: %d left" % raider.health)


func case_walls_stop_bullets() -> void:
	var raider := await _shooting_range(25.0)
	await _give(Items.Kind.RIFLE)
	player.bullets = 5
	var wall := StaticBody3D.new()
	wall.collision_layer = Station.SOLID_LAYER
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4, 4, 4)
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = player.global_position.lerp(raider.global_position, 0.5)
	await frames(3)
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == raider.max_health and player.bullets == 4, "a wall in the way stops the shot")


func case_axe_and_pickaxe_gather() -> void:
	for pair: Array in [[Items.Kind.AXE, world.plan.trees, "tree"], [Items.Kind.PICKAXE, world.plan.rocks, "rock"]]:
		await _give(pair[0])
		var at: Vector3 = pair[1][0]
		player.global_position = world.on_ground(at + Vector3(0, 0, 1.9)) + Vector3.UP * 0.1
		player.rotation.y = 0.0
		player.camera.rotation.x = 0.0
		var before := site.supplies
		for i in 14:
			player.rotation.y = 0.0
			await click(MOUSE_BUTTON_LEFT)
			await frames(45)
		check(site.supplies > before, "hitting a %s brings in %d" % [pair[2], site.supplies - before])


func case_hammer_builds() -> void:
	await _give(Items.Kind.HAMMER)
	var plot: Watchtower = site.get_node("Tower1")
	check(not plot.built, "a plot")
	site.supplies = 100
	player.global_position = plot.global_position + Vector3(0, 0.3, plot.radius() + 1.0)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.3
	await frames(5)
	for i in 30:
		if plot.built:
			break
		await click(MOUSE_BUTTON_LEFT)
		await frames(32)
	check(plot.built and site.supplies < 100, "hammering builds it, for %d" % (100 - site.supplies))
	site.beacon.health = 100
	player.global_position = Vector3(0, 0.3, site.beacon.radius() + 1.2)
	player.rotation.y = 0.0
	await frames(35)
	await click(MOUSE_BUTTON_LEFT)
	check(site.beacon.health > 100, "and mends your fire, to %d" % site.beacon.health)


func case_boots_and_spyglass() -> void:
	var before := player.sprint_speed()
	player.collect(Items.Kind.BOOTS)
	check(player.sprint_speed() > before, "boots: %.1f to %.1f m/s" % [before, player.sprint_speed()])
	player.collect(Items.Kind.SPYGLASS)
	key(KEY_Z, true)
	await frames(40)
	check(player.camera.fov < 20.0, "Z zooms in, to %d degrees" % player.camera.fov)
	key(KEY_Z, false)
	await frames(40)
	check(player.camera.fov > 55.0, "and out")


func case_people_search_houses() -> void:
	foreman.enabled = true
	for i in 4:
		squad.settle(Vector3(i, 0, 5))
	var goods := func() -> int: return site.buildings.filter(func(b: Building) -> bool: return b.has_goods()).size()
	var before: int = goods.call()
	await until(func() -> bool: return goods.call() < before, 55)
	check(goods.call() < before, "someone goes out and empties a house, %d to %d left" % [before, goods.call()])
	check(site.buildings.all(func(b: Building) -> bool: return b.has_goods() or b.has_gift() or b.is_empty()), "but leaves what's for you")
	check(Items.Kind.PISTOL in site.nearest_gift(Vector3.ZERO).loot, "the pistol is still there")


func case_fighters_take_rifles() -> void:
	foreman.enabled = true
	site.collect(Items.Kind.RIFLES, Vector3.ZERO)
	check(site.rifles == 4, "a crate holds four")
	for i in [1, 2]:
		worker(i).arm()
	await frames(60 * 2)
	check(worker(1).has_rifle and worker(2).has_rifle and site.rifles <= 2, "fighters pick them up by themselves")
	check(not worker(3).has_rifle or worker(3).armed, "farmers don't")
	foreman.enabled = false
	squad.order_go(worker(1).global_position, [worker(1)] as Array[Worker])
	await frames(60)
	var shooter := worker(1)
	var raider := spawn_raider(world.walkable_point(shooter.global_position + Vector3(0, 0, -12)))
	raider.set_physics_process(false)
	raider.max_health = 50
	raider.health = 50
	await until(func() -> bool: return raider.health < 50, 12)
	check(raider.health < 50, "and shoot from %d m away" % shooter.global_position.distance_to(raider.global_position))


func case_good_tools_help() -> void:
	check(not site.has_tools(Items.Kind.HOES), "nothing found yet")
	site.collect(Items.Kind.HOES, Vector3.ZERO)
	check(site.has_tools(Items.Kind.HOES), "good hoes are for everyone")
	worker(1).health = 3
	player.health = 3
	site.collect(Items.Kind.MEDKIT, Vector3.ZERO)
	check(worker(1).health == worker(1).max_health and player.health == Player.MAX_HEALTH, "a medkit heals everyone")


func case_only_you_add_people() -> void:
	foreman.enabled = true
	site.supplies = 400
	var before := squad.workers.size()
	await frames(60 * 50)
	check(squad.workers.size() == before and site.supplies >= 300, "nobody adds people for you, however many supplies there are: %d of %d places taken, %d supplies" % [squad.workers.size(), site.room(), site.supplies])
	check(site.lit_outposts().is_empty(), "and nobody lights fires while there's still room")
	for i in 20:
		commander.add_person(true)
	check(squad.workers.size() == site.room(), "E does")
	for house in site.buildings:
		house.loot.clear()
	guide.update()
	site.supplies = 300
	await until(func() -> bool: return not site.lit_outposts().is_empty(), 55)
	check(site.lit_outposts().size() >= 1, "and a full village lights the next fire by itself")


func case_fighters_come_to_help_you() -> void:
	foreman.enabled = true
	for i in [1, 2, 3]:
		worker(i).arm()
	await frames(60)
	player.global_position = world.walkable_point(Vector3(0, 0, 26)) + Vector3.UP * 0.1
	var raider := spawn_raider(world.walkable_point(player.global_position + Vector3(0, 0, 3)))
	raider.max_health = 60
	raider.health = 60
	player.take_damage(1)
	await until(func() -> bool: return squad.fighters().any(func(w: Worker) -> bool: return w.global_position.distance_to(player.global_position) < 8.0), 12)
	check(squad.fighters().any(func(w: Worker) -> bool: return w.global_position.distance_to(player.global_position) < 8.0), "fighters run to your side")


## Walks you through these places in a house, one after the other. Says how far you got.
func _walk(house: Building, places: Array) -> Vector3:
	key(KEY_W, true)
	for at: Vector3 in places:
		var goal := house.inside(at)
		for i in 60 * 4:
			var to := goal - player.global_position
			if Vector2(to.x, to.z).length() < 0.35:
				break
			player.rotation.y = atan2(-to.x, -to.z)
			await frames(1)
	key(KEY_W, false)
	await frames(10)
	return (player.global_position - house.global_position).rotated(Vector3.UP, -house.turn)


func case_every_staircase_leads_up() -> void:
	var ways := {
		Building.CABIN: [Vector3(0, 0, 4.4), Vector3(0.2, 0, 1.6), Vector3(1.9, 0, -0.9), Vector3(2.85, 0, -2.2), Vector3(-1.6, 0, -2.36), Vector3(0.8, 0, 0.8)],
		Building.BARN: [Vector3(0, 0, 5.4), Vector3(-1.5, 0, 2.5), Vector3(-3.5, 0, 3.35), Vector3(-3.58, 0, -1.2), Vector3(0.3, 0, -1.7)],
		Building.RUIN: [Vector3(0, 0, 4.6), Vector3(0.6, 0, 2.2), Vector3(2.5, 0, 2.5), Vector3(2.55, 0, -2.4), Vector3(-1.2, 0, -2.4), Vector3(-2.55, 0, -2.45), Vector3(-2.55, 0, 2.5), Vector3(0.7, 0, 0.9)],
	}
	for kind: int in ways:
		var house: Building = site.buildings.filter(func(b) -> bool: return b.kind == kind)[0]
		player.global_position = house.entry_point() + Vector3.UP * 0.2
		await frames(5)
		var at := await _walk(house, ways[kind])
		var top: float = HousePlans._floors(kind)[-1][0].y
		check(absf(at.y - top) < 0.3, "%s: you walked up to %s, and the top floor is at %.1f" % [Building.TITLES[kind], at.snappedf(0.1), top])


func case_everything_inside_can_be_reached() -> void:
	for kind in Building.KINDS:
		var house: Building = site.buildings.filter(func(b) -> bool: return b.kind == kind)[0]
		var space := root.world_3d.direct_space_state
		for i in 4:
			var at := house.inside(Building.LOOT_SPOTS[kind][i])
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.3, World.LAYER | World.PROP_LAYER))
			check(down and absf(down.position.y - at.y) < 0.20, "%s, place %d: something lying there rests on a surface" % [Building.TITLES[kind], i])


func case_jetpack_flies() -> void:
	player.collect(Items.Kind.JETPACK)
	player.global_position = world.on_ground(Vector3(0, 0, 9)) + Vector3.UP * 0.1
	await frames(10)
	var ground := player.global_position.y
	await tap(KEY_SPACE)
	await frames(50)
	check(player.is_on_floor() and player.fuel == Player.FUEL, "a tap is still just a jump")
	key(KEY_SPACE, true)
	await frames(90)
	check(player.flying and player.global_position.y - ground > 5.0, "holding Space lifts you %.1f m in a second and a half" % (player.global_position.y - ground))
	check(player.is_aloft(), "that's out of raiders' reach")
	var top := 0.0
	var least := Player.FUEL
	for i in 60 * 5:
		await frames(1)
		least = minf(least, player.fuel)
		top = maxf(top, player.global_position.y - ground)
	check(not player.flying and least == 0.0 and top < 36.0, "a full tank gets you %.0f m up, and no farther" % top)
	key(KEY_SPACE, false)
	await frames(60 * 6)
	check(player.is_on_floor() and player.fuel == Player.FUEL and player.health == Player.MAX_HEALTH, "you land unhurt and it fills up again")


func case_no_flying_without_a_jetpack() -> void:
	player.global_position = world.on_ground(Vector3(0, 0, 9)) + Vector3.UP * 0.1
	await frames(10)
	var ground := player.global_position.y
	key(KEY_SPACE, true)
	var top := 0.0
	for i in 60:
		await frames(1)
		top = maxf(top, player.global_position.y - ground)
	key(KEY_SPACE, false)
	check(top < 1.6 and not player.flying, "holding Space without one is a %.1f m jump" % top)


func case_flying_over_water() -> void:
	var plan := world.plan
	var wet := Vector3.INF
	for i in plan.heights.size():
		var at := plan.point(i)
		if world.too_deep(at) and world.too_deep(at + Vector3(6, 0, 0)) and world.too_deep(at - Vector3(6, 0, 0)) and at.length() < wet.length():
			wet = at
	player.collect(Items.Kind.JETPACK)
	var shore := world.walkable_point(wet)
	player.global_position = shore + Vector3.UP * 0.1
	await frames(5)
	var way := (wet - shore) * Vector3(1, 0, 1)
	player.rotation.y = atan2(-way.x, -way.z)
	key(KEY_SPACE, true)
	await frames(60)
	key(KEY_W, true)
	var over := false
	for i in 60 * 3:
		await frames(1)
		over = over or world.too_deep(player.global_position)
	key(KEY_W, false)
	key(KEY_SPACE, false)
	check(over, "you can fly out over deep water")
	await frames(60 * 6)
	check(not world.too_deep(player.global_position) and player.global_position.y > plan.sea_level - World.WADE_DEPTH - 0.3, "and if you come down in it, you're back on dry land")


func case_bombs_and_rockets() -> void:
	var raider := await _shooting_range(14.0)
	var others: Array[Raider] = []
	for i in 3:
		others.append(spawn_raider(raider.global_position + Vector3(i - 1, 0, 1.5)))
	for r in others:
		r.set_physics_process(false)
	player.collect(Items.Kind.BOMBS)
	check(player.tool == Items.Kind.BOMBS and player.bombs == 3, "you find three bombs")
	await frames(60)
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(player.bombs == 2, "a click throws one")
	await frames(150)
	var hurt := ([raider] + others).filter(func(r) -> bool: return not is_instance_valid(r) or r.dead or r.health < r.max_health).size()
	check(hurt >= 3, "it hits %d of 4 raiders standing together" % hurt)
	check(player.health == Player.MAX_HEALTH, "and not you")
	for r in get_nodes_in_group(&"raiders"):
		r.take_damage(1000)
	var far := await _shooting_range(45.0)
	far.max_health = 100
	far.health = 100
	player.collect(Items.Kind.LAUNCHER)
	await frames(60)
	aim_at(far.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	await frames(110)
	check(far.health < 90, "a rocket reaches 45 m: %d of 100 left" % far.health)
	player.bombs = 0
	await click(MOUSE_BUTTON_LEFT)
	check(hud.get_node("Play/Message").text == "No bombs", "none left, and it says so")
	player.global_position = site.get_node("Armory").global_position + Vector3(0, 0.3, 3)
	await frames(60 * 26)
	check(player.bombs == 3, "the armory makes you %d more" % player.bombs)


func case_sword_hits_everyone_in_front() -> void:
	player.collect(Items.Kind.SWORD)
	player.global_position = world.on_ground(Vector3(0, 0, 14)) + Vector3.UP * 0.1
	player.rotation.y = 0.0
	await frames(40)
	var hit: Array[Raider] = []
	for x: float in [-1.4, 0.0, 1.4]:
		var r := spawn_raider(player.global_position + Vector3(x, 0, -1.9))
		r.set_physics_process(false)
		hit.append(r)
	var behind := spawn_raider(player.global_position + Vector3(0, 0, 2.0))
	behind.set_physics_process(false)
	await frames(3)
	await click(MOUSE_BUTTON_LEFT)
	check(hit.all(func(r) -> bool: return r.health < r.max_health), "one swing hits all three in front")
	check(behind.health == behind.max_health, "and nobody behind you")


func case_armor_and_shields() -> void:
	player.collect(Items.Kind.ARMOR)
	for i in 3:
		player.take_damage(2)
	check(player.health == Player.MAX_HEALTH - 3, "armor lets half through: 6 damage took %d" % (Player.MAX_HEALTH - player.health))
	var w: Worker = squad.workers[0]
	w.arm()
	w.take_damage(2)
	w.take_damage(2)
	var plain := w.max_health - w.health
	w.health = w.max_health
	site.collect(Items.Kind.SHIELDS, Vector3.ZERO)
	await frames(40)
	for i in 3:
		w.take_damage(2)
	check(plain == 4 and w.max_health - w.health == 4, "with shields, 6 damage takes %d" % (w.max_health - w.health))
	check(w._body.shield, "and you can see the shield")


func case_stones_for_whoever_is_out_of_reach() -> void:
	for w in squad.workers.duplicate():
		w.take_damage(100)
	var house: Building = site.buildings.filter(func(b) -> bool: return b.kind == Building.RUIN)[0]
	player.set_physics_process(false)
	player.global_position = house.inside(Vector3(2.4, Building.SHAPES[Building.RUIN].y + 1.0, 2.4))
	var raider := spawn_raider(world.walkable_point(house.inside(Vector3(9, 0, 9))))
	raider._angry = 60.0
	raider.toughen(1000)
	var before := player.health
	for i in 60 * 12:
		raider._angry = 60.0
		await frames(1)
	check(player.health < before, "standing still on a tower, stones took %d of your health" % (before - player.health))
	check(player.health > 0, "but one raider alone doesn't knock you out in twelve seconds")


func case_old_saves_get_the_new_things() -> void:
	check(Items.Kind.JETPACK == 17, "new things come after everything older saves know about")
	var houses := site.buildings.filter(func(b) -> bool: return b.loot.any(func(i) -> bool: return i >= Items.Kind.JETPACK))
	check(houses.size() == Items.FINDS.size(), "each new thing is in one house: %d" % houses.size())
	var data := SaveGame.collect(main)
	check(data.kinds == Items.Kind.size(), "a save knows how many things there were")
	# The same game as 1.0.0 would have saved it, with every house searched.
	data.erase("kinds")
	data.player.erase("bombs")
	for house in data.buildings:
		house.loot = []
	await SaveGame.restore(main, data)
	await frames(5)
	var left: Array = []
	for b in site.buildings:
		left.append_array(b.loot)
	left.sort()
	var fresh: Array = Items.FINDS.values()
	fresh.sort()
	check(left == fresh, "an older save still has all the new things to find, and nothing else: %s" % [left])
