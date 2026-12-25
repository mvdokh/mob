extends "res://tests/harness.gd"
## The Mob, your own spear, attack orders, and keeping words off the screen.
## Run everything with tests/run.sh


func selected() -> int:
	return squad.selection().size()


func case_mob() -> void:
	await tap(KEY_Q)
	check(selected() == 5 and squad.is_mob_selected(), "Q selects the whole mob")
	await tap(KEY_Q)
	check(selected() == 0, "Q again drops them all")
	await select([2, 4])
	await tap(KEY_Q)
	check(selected() == 5, "with only some selected, Q takes everyone")
	check(hud.get_node("Play/Roster").get_child(0) is MobChip, "and Mob sits on top of the roster")


## Clears the field, so nobody helps.
func alone() -> void:
	for w in squad.workers.duplicate():
		w.take_damage(100)
	player.global_position = Vector3(20, 0.1, 20)
	player.velocity = Vector3.ZERO
	await frames(5)


func case_you_hit_raiders() -> void:
	await alone()
	var raider := spawn_raider(Vector3(20, 0.1, 17.8))
	aim_at(raider.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == raider.max_health - Player.DAMAGE, "a click hits, %d health left" % raider.health)
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == raider.max_health - Player.DAMAGE, "but not twice at once")
	player.rotation.y += PI
	await frames(40)
	var before := raider.health
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health == before, "nor behind your back")
	aim_at(raider.aim_center())
	Input.action_press("select_aimed")
	await until(func() -> bool: return raider.dead, 4)
	Input.action_release("select_aimed")
	check(raider.dead, "holding the button finishes it")


func case_hitting_comes_before_selecting() -> void:
	player.global_position = Vector3(20, 0.1, 20)
	var w := worker(1)
	w.global_position = Vector3(20, 0.1, 14)
	w.hold()
	await frames(3)
	aim_at(w.aim_center())
	await frames(3)
	check(commander.hovered == w, "a worker is under the crosshair")
	await click(MOUSE_BUTTON_LEFT)
	check(w.selected, "a click selects them")
	var raider := spawn_raider(Vector3(20.8, 0.1, 17.8))
	await frames(2)
	aim_at(w.aim_center())
	await click(MOUSE_BUTTON_LEFT)
	check(raider.health < raider.max_health and w.selected, "with a raider in reach, it hits instead")


func case_raiders_knock_you_out() -> void:
	await alone()
	site.beacon.take_damage(0)
	var raider := spawn_raider(Vector3(20, 0.1, 17.0))
	await until(func() -> bool: return player.health < Player.MAX_HEALTH, 6)
	check(player.health < Player.MAX_HEALTH, "a raider next to you hits you")
	await until(func() -> bool: return player.down, 15)
	check(player.down and not main.over, "enough hits knock you out, but don't end the run")
	await frames(20)
	check(raider.foe is Beacon, "then it moves on")
	await until(func() -> bool: return not player.down, 6)
	check(not player.down and player.health == Player.MAX_HEALTH, "you get up healed")
	check(player.global_position.distance_to(site.beacon.global_position) < 13, "at home")
	check(absf(player.camera.rotation.z) < 0.01 and player.camera.position.y > 1.5, "and standing")
	raider.take_damage(100)
	player.take_damage(4)
	await frames(60 * 7)
	check(player.health == Player.MAX_HEALTH, "small wounds heal by themselves")


func case_mob_attacks() -> void:
	for w in squad.workers:
		w.arm()
	var near := spawn_raider(Vector3(0, 0.1, -26))
	var second := spawn_raider(Vector3(5, 0.1, -30))
	near.set_physics_process(false)
	second.set_physics_process(false)
	await tap(KEY_Q)
	aim_at(near.aim_center())
	await frames(3)
	check(commander.aimed_raider == near, "you can point at a raider")
	await click(MOUSE_BUTTON_RIGHT)
	check(squad.workers.all(func(w: Worker) -> bool: return w.order == Worker.Order.ATTACK and w.doing() == Worker.Doing.FIGHTING), "right click sends the mob after it")
	await until(func() -> bool: return not is_instance_valid(near) or near.dead, 15)
	check(not is_instance_valid(near) or near.dead, "they run it down")
	await until(func() -> bool: return not is_instance_valid(second) or second.dead, 10)
	check(not is_instance_valid(second) or second.dead, "and the next one close by")
	await frames(30)
	check(squad.workers.all(func(w: Worker) -> bool: return w.order == Worker.Order.HOLD), "then they stay put")


func case_new_orders_stop_an_attack() -> void:
	var raider := spawn_raider(Vector3(0, 0.1, -40))
	raider.set_physics_process(false)
	await tap(KEY_Q)
	squad.order_attack(raider)
	await frames(60)
	await tap(KEY_F)
	await frames(60 * 4)
	check(farthest() < 9, "F calls them back, farthest %.1f m" % farthest())
	check(not raider.dead, "and leaves the raider alone")


func words(from: Node) -> int:
	var count := 0
	for label: Node in from.find_children("*", "", true, false):
		if (label is Label or label is Label3D) and label.is_visible_in_tree() and label.modulate.a > 0.01:
			count += label.text.replace("\n", " ").split(" ", false).size()
	return count


func case_few_words() -> void:
	await frames(60 * 4)
	aim_at(Vector3(30, 1, 11))
	await frames(5)
	var numbers := squad.workers.size()  # The ones over people's heads.
	check(words(main) - numbers == 0, "just looking around: no words, only %d" % (words(main) - numbers))
	aim_at(site.beacon.global_position + Vector3.UP * 1.6)
	await frames(5)
	check(words(main) - numbers <= 9, "looking at the beacon: %d words" % (words(main) - numbers))
	main.pause()
	await frames(2)
	check(words(hud) <= 50, "start screen: %d words" % words(hud))
	for station in site.get_children():
		if station is Station:
			station.highlighted = true
			station._refresh_label()
			check(station._label.text.split("\n").size() <= 2, "label: %s" % station._label.text.replace("\n", " / "))
