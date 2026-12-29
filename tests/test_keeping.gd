extends "res://tests/harness.gd"
## Step 5: saving and going on, the menu, the settings and the tutorial. Saves go to a
## temporary file of their own. Run everything with tests/run.sh


func make_plan() -> WorldPlan:
	SaveGame.path = OS.get_temp_dir().path_join("mob_test_%d.save" % OS.get_process_id())
	return WorldPlan.generate(4)


## Quits and starts the game again, the way it goes when you open it.
func _open_again() -> void:
	main.queue_free()
	await process_frame
	paused = false
	adopt(load("res://scenes/main.tscn").instantiate())
	root.add_child(main)
	current_scene = main
	await frames(12)


func _press(text: String) -> void:
	for button: Button in hud.menu.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			await click(MOUSE_BUTTON_LEFT, root.get_screen_transform() * button.get_global_rect().get_center())
			await frames(2)
			return
	check(false, "there's a button called %s" % text)


func _buttons() -> Array:
	return hud.menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree()).map(func(b: Button) -> String: return b.text)


func case_save_and_go_on() -> void:
	SaveGame.on = true
	check(not SaveGame.exists(), "no saved game yet")
	# A bit of everything.
	site.supplies = 500
	for i in 3:
		commander.add_person(true)
	for i in [1, 2]:
		worker(i).arm()
	worker(1).take_rifle()
	worker(2).health = 7
	site.tools[Items.Kind.HOES] = true
	site.rifles = 3
	var lit := site.outposts[2]
	lit.known = true
	lit.light()
	lit.health = 22
	site.outposts[5].turn_red()
	site.get_node("Farm2").built = true
	site.get_node("Farm2")._rebuild_look()
	site.beacon.health = 123
	site.camps[0].health = 111
	site.camps[2].asleep = 13
	site.camps[3].red = false
	site.camps[3].built = true
	var house := site.buildings[0]
	house.known = true
	house.remove(house.loot[0])
	player.collect(Items.Kind.RIFLE)
	player.bullets = 7
	player.global_position = world.walkable_point(Vector3(9, 0, 9)) + Vector3.UP * 0.1
	player.rotation.y = 1.25
	player.health = 5
	squad.order_station(site.get_node("Farm"), [worker(3)] as Array[Worker])
	squad.order_go(world.walkable_point(Vector3(20, 0, 10)), [worker(4)] as Array[Worker])
	squad.order_follow([worker(5)] as Array[Worker])
	var guard := spawn_raider(site.camps[0].global_position + Vector3(4, 0.2, 0))
	guard.duty = Raider.Duty.GUARD
	guard.claim = site.camps[0]
	guard.post = guard.global_position
	guard.health = 9
	raids.phase = Raids.Phase.GATHERING
	raids.number = 4
	raids.clock = 11.0
	raids.camps.assign([world.plan.camps[0]])
	main.seconds = 321.0
	main.people_lost = 2
	main.get_node("Weather").hour = 20.5
	await frames(2)
	var before := SaveGame.collect(main)
	main.save()
	check(SaveGame.exists(), "saved, %d KB" % (FileAccess.get_file_as_bytes(SaveGame.path).size() / 1024))

	await _open_again()
	check(paused and hud.menu.play_text == "Continue", "opening the game again offers to continue")
	check(world.plan.land_seed == 4, "on the same land")
	main.resume()
	await frames(20)
	var after := SaveGame.collect(main)
	for what: String in ["land", "supplies", "tools", "rifles", "people_lost", "stations", "buildings"]:
		check(after[what] == before[what], "%s: %s" % [what, str(after[what]).left(60)])
	check(absf(after.seconds - 321.0) < 2.0, "the time played")
	check(after.fires.size() == before.fires.size() and range(after.fires.size()).all(func(i: int) -> bool: return after.fires[i].built == before.fires[i].built and after.fires[i].red == before.fires[i].red and after.fires[i].health == before.fires[i].health and after.fires[i].asleep == before.fires[i].asleep), "every fire and camp")
	check(site.red_camps().size() == 3 and site.camps[2].asleep == 13, "with the camps you've beaten")
	check(after.seen.count(255) >= before.seen.count(255) and before.seen.count(255) > 20, "and the part of the map you've seen")
	check(after.player.at.distance_to(before.player.at) < 0.6 and absf(after.player.yaw - 1.25) < 0.01, "where you stood and looked")
	check(after.player.owned == before.player.owned and player.tool == Items.Kind.RIFLE and player.bullets == 7, "what you carry")
	check(absf(main.get_node("Weather").hour - 20.5) < 0.1, "the time of day, %.2f" % main.get_node("Weather").hour)
	check(raids.phase == Raids.Phase.GATHERING and raids.number == 4 and raids.camps == before.raids.camps, "the raid that's on its way")
	check(raids.get_children().any(func(n: Node) -> bool: return n is Smoke), "with its smoke")
	check(get_nodes_in_group(&"raiders").size() == 1 and get_nodes_in_group(&"raiders")[0].health == 9 and get_nodes_in_group(&"raiders")[0].claim == site.camps[0], "their guards")
	check(squad.workers.size() == 9 and squad.fighters().size() == 2, "all %d people" % squad.workers.size())
	check(squad.workers[0].has_rifle and squad.workers[1].health == 7 and range(9).all(func(i: int) -> bool: return squad.workers[i]._color == before.people[i].color), "each as they were")
	check(squad.workers[2].station == site.get_node("Farm") and not squad.workers[2].auto, "still on the job you gave them")
	check(squad.workers[4].order == Worker.Order.FOLLOW, "still following you")
	check(squad.workers[3].order in [Worker.Order.GO, Worker.Order.HOLD] and squad.workers[3].target.distance_to(before.people[3].target) < 2.0, "still going where you sent them")
	SaveGame.forget()


func case_half_built_things_are_paid_back() -> void:
	site.supplies = 100
	var plot: Watchtower = site.get_node("Tower1")
	squad.order_station(plot, [worker(1)] as Array[Worker])
	await until(func() -> bool: return site.supplies < 100, 15)
	check(site.supplies < 100 and not plot.built, "paid %d, not built yet" % (100 - site.supplies))
	check(SaveGame.collect(main).supplies == 100, "a saved game gives it back")


func case_saves_by_itself() -> void:
	SaveGame.on = true
	main._save_clock = 0.5
	await frames(60)
	check(SaveGame.exists(), "every minute")
	SaveGame.forget()
	await tap(KEY_ESCAPE)
	check(SaveGame.exists(), "when you pause")
	main.resume()
	SaveGame.forget()
	raids.beaten_back.emit()
	check(SaveGame.exists(), "after a raid")
	site.beacon.take_damage(1000)
	await frames(5)
	check(main.over and not SaveGame.exists(), "and it's gone when your fire goes out")
	main.save()
	check(not SaveGame.exists(), "for good")


func case_broken_save() -> void:
	SaveGame.on = true
	for bytes: PackedByteArray in ["not a saved game, just some words".to_utf8_buffer(), PackedByteArray([1, 2]), PackedByteArray()]:
		var file := FileAccess.open(SaveGame.path, FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		check(SaveGame.read().is_empty(), "%d bytes of nonsense are ignored" % bytes.size())
	main.save()
	var whole := FileAccess.get_file_as_bytes(SaveGame.path)
	var data := SaveGame.read()
	check(data.get("land") == 4, "a good one is read")
	data.version = 999
	var newer := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	var bytes := var_to_bytes(data)
	newer.store_buffer(SaveGame._check(bytes))
	newer.store_buffer(bytes)
	newer.close()
	check(SaveGame.read().is_empty(), "one from another version isn't")
	var cut := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	cut.store_buffer(whole.slice(0, whole.size() / 2))
	cut.close()
	await _open_again()
	check(paused and hud.menu.play_text == "Play", "a save cut in half starts a new game")
	SaveGame.forget()


func case_menu() -> void:
	SaveGame.on = true
	await tap(KEY_ESCAPE)
	check(_buttons() == ["Resume", "New game", "Difficulty: Normal", "Settings", "Controls", "Quit"], "%s" % [_buttons()])
	await _press("Settings")
	check("Back" in _buttons() and not "Resume" in _buttons(), "settings: %s" % [_buttons()])
	await tap(KEY_ESCAPE)
	check(paused and "Resume" in _buttons(), "Esc goes back")
	await _press("Controls")
	check(_buttons() == ["Back"], "controls")
	await _press("Back")
	await _press("Resume")
	check(not paused and not hud.menu.visible, "back to the game")
	await tap(KEY_ESCAPE)
	await _press("New game")
	check(paused and "End this game?" in _buttons(), "a new game asks first")
	await _press("End this game?")
	await frames(12)
	adopt(current_scene)
	check(not paused and world.plan.land_seed != 4 and not SaveGame.exists(), "then starts on another land, %d" % world.plan.land_seed)
	SaveGame.forget()


func case_difficulty() -> void:
	var fort: Stronghold = site.camps[-1]
	var guards: Array[int] = []
	var raiders: Array[int] = []
	raids.number = 5
	await tap(KEY_ESCAPE)
	for level in ["Normal", "Hard", "Easy"]:
		check("Difficulty: " + level in _buttons(), "%s" % [_buttons()])
		guards.append(rival.guards_wanted(fort))
		raiders.append(raids.strength())
		await _press("Difficulty: " + level)
	check(paused and "Difficulty: Normal" in _buttons(), "and around again, still in the menu")
	check(raiders[2] < raiders[0] and raiders[0] < raiders[1], "raid 5 brings %d, %d on hard, %d on easy" % raiders)
	check(guards[2] < guards[0] and guards[0] < guards[1], "the fort has %d guards, %d on hard, %d on easy" % guards)


func case_easier_halfway() -> void:
	rival.enabled = true
	await frames(60)
	var camp: Stronghold = site.camps[-1]
	var before := camp.guard_count()
	Settings.difficulty = Settings.Difficulty.EASY
	await frames(60)
	check(camp.guard_count() < before and camp.guard_count() == rival.guards_wanted(camp), "%d guards at a camp far away, then %d" % [before, camp.guard_count()])


func case_best_time() -> void:
	main.seconds = 754.0
	main.finish(true)
	var summary: String = hud.get_node("End/Box/Summary").text
	check("12:34" in summary and "Normal" in summary and "New best time" in summary, summary.replace("\n", " / "))
	check(not Settings.record(800.0) and Settings.best[1] == 754.0, "a slower one doesn't count")
	check(Settings.record(700.0) and Settings.best[1] == 700.0, "a faster one does")
	check(Settings.best[0] == 0.0 and Settings.best[2] == 0.0, "each difficulty has its own")
	main.over = false
	main.finish(true)
	check("Best 11:40" in hud.get_node("End/Box/Summary").text, "and it's shown when you don't beat it")
	main.over = false
	main.finish(false)
	check(not "est" in hud.get_node("End/Box/Summary").text, "never when you lose")


func case_settings() -> void:
	Settings.sound = 0.5
	Settings.mouse = 2.0
	Settings.view = 80.0
	Settings.detail = Settings.Detail.LOW
	hud.menu.settings_changed.emit()
	await frames(40)
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 0.5) < 0.01, "sound")
	check(absf(player.camera.fov - 80.0) < 0.5, "view angle, %d" % player.camera.fov)
	check(root.scaling_3d_scale == 0.5, "detail")
	var yaw := player.rotation.y
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(100, 0)
	e.screen_relative = Vector2(100, 0)
	Input.parse_input_event(e)
	await frames(3)
	check(absf(yaw - player.rotation.y - 100 * player.mouse_sensitivity * 2.0) < 0.001, "mouse speed")
	await tap(KEY_ESCAPE)
	await _press("Settings")
	await _press("Low")
	check(Settings.detail == Settings.Detail.MEDIUM and "Medium" in _buttons(), "a click goes to the next choice")
	check(not FileAccess.file_exists(Settings.PATH) or not Settings.is_real_run(), "tests leave your own settings alone")


func case_tutorial() -> void:
	raids.enabled = true
	main.start_tutorial()
	var tutorial: Tutorial = guide.tutorial
	await frames(20)
	guide.update()
	check(raids.waiting and guide.text == "Look around", "first: %s" % guide.text)
	var clock := raids.clock
	for i in 20:
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(60, 0)
		e.screen_relative = Vector2(60, 0)
		Input.parse_input_event(e)
		await frames(1)
	await frames(3)
	check(tutorial.step == Tutorial.WALK, "then walk")
	player.rotation.y = PI
	key(KEY_W, true)
	await until(func() -> bool: return tutorial.step != Tutorial.WALK, 6)
	key(KEY_W, false)
	check(tutorial.step == Tutorial.ADD, "then add people")
	await tap(KEY_E)
	check(tutorial.step == Tutorial.PICK, "then pick them")
	await tap(KEY_Q)
	check(tutorial.step == Tutorial.SEND, "then send them")
	aim_at(player.global_position + -player.global_basis.z * 12.0)
	await frames(3)
	await click(MOUSE_BUTTON_RIGHT)
	check(tutorial.step == Tutorial.FREE, "then back to work")
	await tap(KEY_R)
	check(tutorial.step == Tutorial.HIT, "then hit")
	player.camera.rotation.x = 1.0
	await frames(3)
	await click(MOUSE_BUTTON_LEFT)
	check(tutorial.step == Tutorial.HOUSE, "then a house")
	guide.update()
	check(guide.at.distance_to(site.nearest_gift(Vector3.ZERO).mark_point()) < 0.1, "with a marker on it")
	check(raids.clock == clock, "the first raid waits all this time")
	player.collect(Items.Kind.PISTOL)
	await frames(3)
	guide.update()
	check(tutorial.step == Tutorial.GOAL and "fire" in guide.text, "last: %s" % guide.text)
	await frames(60 * 8)
	check(guide.tutorial == null and not raids.waiting and not Settings.tutorial, "and it's over")
	guide.update()
	check(guide.text != "" and raids.clock < clock, "then the usual advice: %s" % guide.text)


func case_tutorial_can_be_skipped() -> void:
	main.start_tutorial()
	await frames(5)
	guide.update()
	check("Tab" in guide.hint, "it says how: %s" % guide.hint)
	await tap(KEY_TAB)
	check(guide.tutorial == null and not raids.waiting and not Settings.tutorial, "Tab ends it")


## Stations used to keep the places of people who were swapped for saved ones. Nobody could
## work there from then on.
func case_going_on_frees_every_place() -> void:
	site.supplies = 60
	var data := SaveGame.collect(main)
	var tower: Station = site.get_node("Tower1")
	var farm2: Station = site.get_node("Farm2")
	for i in 4:
		squad.order_station([site.get_node("Farm"), site.get_node("Armory"), farm2, tower][i], [worker(i + 1)] as Array[Worker])
	check(site.supplies < 60 and farm2.crew.size() == 1, "people are on their way, and the tower is paid for")
	await SaveGame.restore(main, data)
	await frames(5)
	var gone := SaveGame._stations(site).filter(func(s) -> bool:
		return s.crew.any(func(w) -> bool: return not is_instance_valid(w) or not w in squad.workers))
	check(gone.is_empty(), "no place is kept for someone who's gone: %s" % str(gone))
	check(site.supplies == 60 and tower.refundable() == 0, "supplies are as saved: %d" % site.supplies)
	squad.order_station(farm2, [squad.workers[0]] as Array[Worker])
	await until(func() -> bool: return farm2.built, 15.0)
	check(farm2.built, "and the second farm can be built")


## Going to full screen on a Mac lets the game run on for a moment, right in the middle of
## starting up. Nobody may begin to work before the saved people are back.
func case_nothing_happens_while_starting() -> void:
	SaveGame.on = true
	SaveGame.write(main)
	main.queue_free()
	await process_frame
	paused = false
	var next: Node3D = load("res://scenes/main.tscn").instantiate()
	var was_paused: Array[bool] = []
	next.get_node("Squad").roster_changed.connect(func() -> void:
		if next.is_node_ready() or next.squad:
			was_paused.append(paused))
	adopt(next)
	root.add_child(main)
	current_scene = main
	check(was_paused.size() >= 6 and not false in was_paused, "time stands still while saved people come back: %s" % str(was_paused))
	await frames(12)
	check(paused and hud.menu.visible, "and behind the menu")
	main.resume()
	check(not paused, "until you play")


func case_light_gives_way_and_comes_back() -> void:
	var sharp: Sharpness = main.get_node("Sharpness")
	var air: Environment = main.get_node("Environment").environment
	var sun: DirectionalLight3D = main.get_node("Sun")
	sharp.set_process(false)
	Settings.detail = Settings.Detail.AUTO
	sharp.refresh()
	check(sharp.light == Sharpness.Light.FINEST and air.ssao_enabled, "it starts with the finest light")
	for i in 25:
		sharp.adapt(40.0, 0.1)
	check(sharp.light == Sharpness.Light.FINE and not air.ssao_enabled and sun.light_angular_distance > 0.0, "when it's slow, the shade in corners goes first and soft shadows stay")
	for i in 25:
		sharp.adapt(40.0, 0.1)
	check(sharp.light == Sharpness.Light.PLAIN and sun.shadow_enabled, "then the soft shadows, but never all shadows")
	for i in 400:
		sharp.adapt(60.0, 0.1)
	check(sharp.light == Sharpness.Light.FINEST, "it all comes back once it runs smoothly")
	for i in 25:
		sharp.adapt(40.0, 0.1)
	for i in 400:
		sharp.adapt(60.0, 0.1)
	check(sharp.light == Sharpness.Light.FINE, "but slower each time, so it doesn't flicker")
	Settings.detail = Settings.Detail.LOW
	sharp.refresh()
	check(sharp.light == Sharpness.Light.PLAIN, "Low stays plain")
	Settings.detail = Settings.Detail.AUTO
	sharp.refresh()
