extends "res://tests/harness.gd"
## What the different raiders do, and what the red side gets up to between raids.
## Run everything with tests/run.sh


func _spawn(kind: Raider.Kind, at: Vector3) -> Raider:
	var r := raids.spawn(world.on_ground(at), true, kind)
	r.beacon = site.beacon
	return r


func _kinds(count: int) -> Array:
	return range(count).map(func(i: int) -> Raider.Kind: return raids.kind_for(i))


func case_raids_bring_new_kinds() -> void:
	raids.number = 1
	check(_kinds(2).all(func(k: int) -> bool: return k == Raider.Kind.BRAWLER), "the first raid is only brawlers")
	for step: Array in [[Raids.THIEVES_FROM, Raider.Kind.THIEF, "a thief"], [Raids.ARCHERS_FROM, Raider.Kind.ARCHER, "an archer"], [Raids.BRUTES_FROM, Raider.Kind.BRUTE, "a brute"], [Raids.CHIEFS_FROM, Raider.Kind.CHIEF, "a chief"]]:
		raids.number = step[0]
		check(step[1] in _kinds(Raids.SIZES[step[0] - 1]), "raid %d has %s" % [step[0], step[2]])
		raids.number -= 1
		check(not step[1] in _kinds(Raids.SIZES[step[0] - 2]), "and the one before doesn't")
	raids.number = 8
	var kinds := _kinds(26)
	check(kinds.count(Raider.Kind.CHIEF) == 1 and kinds.count(Raider.Kind.BRAWLER) >= 8, "later there's one chief and still %d brawlers" % kinds.count(Raider.Kind.BRAWLER))


func case_raids_grow_with_the_village() -> void:
	raids.number = 5
	var small := raids.strength()
	for i in 34:
		squad.settle(world.on_ground(Vector3(-20 + i % 8, 0, -20 + floorf(i / 8.0))))
	@warning_ignore("integer_division")
	check(raids.strength() == small + (squad.workers.size() - Raids.VILLAGE) / Raids.PEOPLE_PER_RAIDER, "%d people bring %d raiders instead of %d" % [squad.workers.size(), raids.strength(), small])


func case_some_go_straight_home() -> void:
	raids.number = 2
	raids.camps.assign([Vector3(60, 0, 0), Vector3(-60, 0, 0)])
	raids._attack()
	check(raids.party().all(func(r: Raider) -> bool: return r.beacon == null), "early raids go for whichever fire is closest")
	for r: Raider in raids.party():
		r.take_damage(1000)
	raids.number = 5
	raids._attack()
	var party := raids.party()
	var homeward := party.filter(func(r: Raider) -> bool: return r.beacon == site.beacon).size()
	check(homeward == ceili(party.size() / 2.0), "later ones send %d of %d straight home" % [homeward, party.size()])


func case_archers_shoot_from_afar() -> void:
	var w := worker(1)
	w.global_position = world.on_ground(Vector3(30, 0, 30))
	w.hold()
	for other in people:
		if other != w:
			other.global_position = world.on_ground(Vector3(-60, 0, -60))
	player.global_position = world.on_ground(Vector3(-60, 0, -50))
	var archer := _spawn(Raider.Kind.ARCHER, Vector3(30, 0, 44))
	var before := w.health
	await until(func() -> bool: return w.health < before, 6)
	var gap := archer.global_position.distance_to(w.global_position)
	check(w.health < before and gap > 8.0, "it hits someone from %.1f m away" % gap)
	w.global_position = archer.global_position + Vector3(2.5, 0, 0)
	await frames(80)
	gap = archer.global_position.distance_to(w.global_position)
	check(gap > 4.0, "and backs off to %.1f m when they get close" % gap)


func case_arrows_can_be_dodged() -> void:
	for w in people:
		w.global_position = world.on_ground(Vector3(-60, 0, -60))
	player.set_physics_process(false)
	player.global_position = world.on_ground(Vector3(30, 0, 30))
	var before := player.health
	Raider._arrow_lands(player.get_instance_id(), player.global_position + Vector3(3, 0, 0), 2)
	check(player.health == before, "step aside and it misses")
	Raider._arrow_lands(player.get_instance_id(), player.global_position, 2)
	check(player.health < before, "stand still and it doesn't")


func case_brutes_hit_several_at_once() -> void:
	var brute := _spawn(Raider.Kind.BRUTE, Vector3(30, 0, 30))
	brute.set_physics_process(false)
	var group := people.slice(0, 3)
	for i in 3:
		group[i].set_physics_process(false)
		group[i].global_position = brute.global_position + Vector3((i - 1) * 1.1, 0, -1.6)
	var behind := people[3]
	behind.set_physics_process(false)
	behind.global_position = brute.global_position + Vector3(0, 0, 1.6)
	await frames(2)
	var health := behind.health
	brute._cooldown = 0.0
	brute._strike(group[1])
	check(group.all(func(w: Worker) -> bool: return w.health < w.max_health), "one swing hits all three in front")
	check(behind.health == health, "and nobody behind it")
	check(brute.max_health > 3 * 8, "it takes %d damage to beat" % brute.max_health)


func case_thieves_run_off_with_supplies() -> void:
	player.global_position = world.on_ground(Vector3(-60, 0, -50))
	for w in people:
		w.global_position = world.on_ground(Vector3(-60, 0, -60))
	site.supplies = 50
	var said: Array[String] = []
	raids.announced.connect(func(text: String) -> void: said.append(text))
	var thief := _spawn(Raider.Kind.THIEF, Vector3(0, 0, 22))
	thief.den = Vector3(0, 0, 40)
	await until(func() -> bool: return thief.stolen > 0, 14)
	check(thief.stolen == Raider.HAUL and site.supplies == 50 - Raider.HAUL, "it takes %d supplies" % thief.stolen)
	check(thief._body.loot and said.has("Stop the thief!"), "you can see the sack, and you're told")
	thief.take_damage(1000)
	check(site.supplies == 50, "beat it and you get them back")
	var second := _spawn(Raider.Kind.THIEF, Vector3(0, 0, 14))
	second.den = Vector3(0, 0, 40)
	await until(func() -> bool: return raids.party().is_empty(), 25)
	check(raids.party().is_empty() and site.supplies == 50 - Raider.HAUL, "let it go and they're gone")
	check(raids.raiders_left() == 0 and said.has("The thief got away"), "so the raid can end")


func case_fighters_chase_thieves() -> void:
	foreman.enabled = true
	player.global_position = world.on_ground(Vector3(-60, 0, -50))
	for w in people:
		w.arm()
		w.dismiss()
	var said: Array[String] = []
	raids.announced.connect(func(text: String) -> void: said.append(text))
	var thief := _spawn(Raider.Kind.THIEF, Vector3(0, 0, 16))
	thief.den = Vector3(0, 0, 70)
	thief.stolen = 10
	await until(func() -> bool: return raids.party().is_empty(), 20)
	check(raids.party().is_empty(), "they catch it without being told")
	check(said.has("You got it back"), "and bring back what it took")


func case_a_thief_gets_away_from_a_chaser() -> void:
	player.global_position = world.on_ground(Vector3(-60, 0, -50))
	for w in people:
		w.global_position = world.on_ground(Vector3(-60, 0, -60))
	var thief := _spawn(Raider.Kind.THIEF, Vector3(0, 0, 40))
	thief.stolen = 10
	thief.den = Vector3(0, 0, 60)
	var chaser := worker(1)
	chaser.arm()
	chaser.global_position = world.on_ground(Vector3(0, 0, 10))
	chaser.attack(thief)
	await until(func() -> bool: return raids.party().is_empty(), 20)
	await frames(30)
	check(raids.party().is_empty() and chaser.foe == null, "the thief is gone, and whoever chased it knows")
	SaveGame.collect(main)
	await until(func() -> bool: return chaser.order != Worker.Order.ATTACK, 5)
	check(chaser.order != Worker.Order.ATTACK, "so they go back to what they do")


func case_raiders_give_up_on_who_they_cant_reach() -> void:
	player.global_position = world.on_ground(Vector3(-60, 0, -50))
	for w in people:
		w.set_physics_process(false)
		w.global_position = world.on_ground(Vector3(60, 0, 60))
	var block: Array = world.plan.blocks[6]  # Shut one in the tallest one.
	var w := worker(1)
	w.global_position = Vector3(block[0], 0.0, block[1])
	var archer := _spawn(Raider.Kind.ARCHER, w.global_position + Vector3(block[2] / 2.0 + 6.0, 0, 0))
	await until(func() -> bool: return archer.foe == w, 3)
	check(archer.foe == w, "it goes for someone who's out of reach")
	await until(func() -> bool: return archer.foe == site.beacon, 14)
	check(archer.foe == site.beacon, "but not forever")


func case_a_raid_that_drags_on() -> void:
	raids.enabled = true
	raids.phase = Raids.Phase.FIGHT
	raids.clock = 0.0
	var last := _spawn(Raider.Kind.BRAWLER, Vector3(60, 0, 60))
	last.set_physics_process(false)
	await frames(30)
	check(raids.phase == Raids.Phase.FIGHT and raids.number == 1, "a raid goes on while someone's left")
	raids.clock = -Raids.LONGEST + 0.2
	await frames(30)
	check(raids.phase == Raids.Phase.CALM and raids.number == 2, "but the next one doesn't wait forever")


func case_a_chief_leads() -> void:
	var chief := _spawn(Raider.Kind.CHIEF, Vector3(40, 0, 40))
	var near := _spawn(Raider.Kind.BRAWLER, Vector3(44, 0, 40))
	var far := _spawn(Raider.Kind.BRAWLER, Vector3(40, 0, 75))
	await frames(20)
	check(near._haste() < 1.0 and far._haste() == 1.0, "raiders near a chief hit faster")
	chief.take_damage(1000)
	await frames(130)
	check(near._haste() == 1.0, "until it falls")


func case_kinds_are_saved() -> void:
	raids.spawn(world.on_ground(Vector3(40, 0, 40)), true, Raider.Kind.BRUTE).set_physics_process(false)
	var thief := raids.spawn(world.on_ground(Vector3(50, 0, 40)), true, Raider.Kind.THIEF)
	thief.set_physics_process(false)
	thief.stolen = 12
	thief.den = Vector3(60, 0, 60)
	var data := SaveGame.collect(main)
	for r: Raider in get_nodes_in_group(&"raiders"):
		r.remove_from_group(&"raiders")
		r.queue_free()
	await frames(2)
	await SaveGame.restore(main, data)
	var back := get_nodes_in_group(&"raiders")
	check(back.size() == 2 and back[0].kind == Raider.Kind.BRUTE and back[0].max_health == 30, "a brute is still a brute")
	check(back[1].kind == Raider.Kind.THIEF and back[1].stolen == 12 and back[1].den == Vector3(60, 0, 60), "and a thief still has your supplies")
	for r: Dictionary in data.raiders:  # A save from before there were kinds.
		for key: String in ["kind", "den", "haul", "stolen"]:
			r.erase(key)
	for key: String in ["patrol_clocks", "wanted", "wanted_clock", "rest"]:
		data.rival.erase(key)
	for r: Raider in back:
		r.remove_from_group(&"raiders")
		r.queue_free()
	await SaveGame.restore(main, data)
	check(get_nodes_in_group(&"raiders").all(func(r: Raider) -> bool: return r.kind == Raider.Kind.BRAWLER), "older saves still open")


func case_everyone_has_a_body() -> void:
	Puppet.animate = true
	for kind: Raider.Kind in Raider.Kind.values():
		var r := raids.spawn(world.on_ground(Vector3(40 + kind * 3, 0, 40)), true, kind)
		await frames(3)
		check(r._body.kind == kind and r._body._tools.size() == 1 and r._body.tool == Raider.KINDS[kind].tool, "%s holds its own weapon" % Raider.Kind.keys()[kind].to_lower())
	Puppet.animate = false
	for look in BodyPlans.LOOKS:
		if BodyPlans.head(look, BodyPlans.VILLAGER).get_surface_count() == 0 or BodyPlans.hair(look).get_surface_count() == 0:
			check(false, "face %d is empty" % look)
	for item: Items.Kind in Items.Kind.values():
		var box := ItemPlans.item(item).get_aabb()
		if box.size.length() < 0.05 or box.size.length() > 3.0:
			check(false, "%s is %.2f m" % [Items.Kind.keys()[item], box.size.length()])
	check(true, "and every face and item has a model")


func case_bodies_swap_by_distance() -> void:
	Puppet.animate = true
	player.set_physics_process(false)
	player.global_position = world.on_ground(Vector3(0, 0, 60))
	var r := raids.spawn(world.on_ground(Vector3(0, 0, 0)), true, Raider.Kind.CHIEF)
	r.set_physics_process(false)
	var body := r._body
	await frames(40)
	var is_seen := func(m: MeshInstance3D) -> bool: return m.visible and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	check(not body._is_close and not body._fine[0].is_inside_tree() and body._simple.all(is_seen), "far away you see the simple body")
	player.global_position = world.on_ground(Vector3(0, 0, 8))
	await frames(40)
	check(body._is_close and body._fine.all(func(m: MeshInstance3D) -> bool: return m.is_inside_tree()) and not body._simple.any(is_seen), "up close the detailed one, and never both")
	body.loot = true
	await frames(3)
	check(body._fine[-1].is_inside_tree() and not is_seen.call(body._simple[-1]), "whatever they pick up follows along")
	var count := body._fine.size()
	body.loot = false
	await frames(3)
	check(body._fine.size() == count - 1 and body._fine_joints.all(func(n: Variant) -> bool: return is_instance_valid(n)), "and goes when they put it down")
	r.take_damage(1)
	await frames(2)
	check(body._dye_flash > 0.0, "a hit still flashes")
	player.global_position = world.on_ground(Vector3(0, 0, 60))
	await frames(40)
	var parts := body._fine.duplicate()
	r.free()
	check(not parts.any(func(m: Variant) -> bool: return is_instance_valid(m)), "nothing is left behind when they're gone")
	Puppet.animate = false
