class_name SaveGame
## Keeps the run you're in, so you can stop and go on later. The land itself is grown again
## from its number; this only holds what has changed on it. There's one saved game. It's
## written every minute, after each raid and whenever you pause, and deleted when a run ends.

const VERSION := 2
const CHECK_SIZE := 16

static var path := "user://game.save"
static var on := false              ## Set by the game itself, or by a test with its own path.


static func exists() -> bool:
	return on and FileAccess.file_exists(path)


static func forget() -> void:
	if exists():
		DirAccess.remove_absolute(path)


## An empty dictionary if there's no saved game, or none this version can use.
static func read() -> Dictionary:
	if not exists():
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= CHECK_SIZE:
		return {}
	var check := file.get_buffer(CHECK_SIZE)
	var bytes := file.get_buffer(file.get_length() - CHECK_SIZE)
	if check != _check(bytes):
		return {}
	var data: Variant = bytes_to_var(bytes)  # Plain values only, never objects.
	if data is Dictionary and data.get("version") == VERSION and data.get("land_version") == WorldPlan.VERSION:
		return data
	return {}


## Written next to the old one first, so a crash halfway can't ruin it.
static func write(main: Node3D) -> void:
	if not on:
		return
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if not file:
		push_warning("Can't save the game: %s" % error_string(FileAccess.get_open_error()))
		return
	var bytes := var_to_bytes(collect(main))
	file.store_buffer(_check(bytes))
	file.store_buffer(bytes)
	file.close()
	DirAccess.rename_absolute(path + ".new", path)


## Tells whether the file is whole. It goes in front of everything else.
static func _check(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(bytes)
	return context.finish()


# --- Everything worth keeping ---

static func collect(main: Node3D) -> Dictionary:
	var site: Site = main.site
	var squad: Squad = main.squad
	var player: Player = main.get_node("Player")
	var weather: Weather = main.get_node("Weather")
	var stations := _stations(site)
	var fires := site.fires
	var supplies := site.supplies
	for station: Station in stations + fires:
		supplies += station.refundable()  # Half-built things start over, so you get that back.
	return {
		version = VERSION,
		land_version = WorldPlan.VERSION,
		kinds = Items.Kind.size(),
		land = main.world.plan.land_seed,
		seconds = main.seconds,
		people_lost = main.people_lost,
		supplies = supplies,
		tools = site.tools.keys(),
		rifles = site.rifles,
		weather = weather.remember(),
		player = {
			at = player.global_position if not player.down else player.home, yaw = player.rotation.y, pitch = player.camera.rotation.x,
			health = maxi(player.health, 1), owned = player.owned.duplicate(), tool = player.tool, bullets = player.bullets, bombs = player.bombs,
		},
		stations = stations.map(func(s) -> Dictionary: return {built = s.built, health = s.health if s is Beacon else 0}),
		fires = fires.map(func(o) -> Dictionary: return {built = o.built, red = o.red, known = o.known, health = o.health, asleep = o.asleep}),
		buildings = site.buildings.map(func(b) -> Dictionary: return {loot = b.loot.duplicate(), known = b.known}),
		people = squad.workers.map(func(w) -> Dictionary: return _person(w, stations, fires)),
		raiders = main.get_tree().get_nodes_in_group(&"raiders").map(func(r) -> Dictionary:
			return {at = r.global_position, duty = r.duty, claim = fires.find(r.claim), post = r.post, health = r.health, full = r.max_health, stray = r.stray,
				kind = r.kind, homeward = r.beacon == site.beacon, den = r.den, haul = r.haul, stolen = r.stolen}),
		raids = {phase = main.raids.phase, number = main.raids.number, clock = main.raids.clock, camps = main.raids.camps.duplicate()},
		rival = main.rival.remember(fires),
		seen = main.get_node("Scout").seen,
	}


static func _person(w: Worker, stations: Array, fires: Array) -> Dictionary:
	return {
		at = w.station.entry_point() if w.perched else w.global_position, armed = w.armed, rifle = w.has_rifle, health = w.health, color = w._color,
		auto = w.auto, order = w.order, target = w.target, station = stations.find(w.station) if w.station and w.station.built else -1,
		prey = fires.find(w._prey) if is_instance_valid(w._prey) and w._prey is Outpost else -1,
	}


## Puts it all back. The land has to be the one it was saved on, and freshly built.
static func restore(main: Node3D, data: Dictionary) -> void:
	var site: Site = main.site
	var squad: Squad = main.squad
	var player: Player = main.get_node("Player")
	var stations := _stations(site)
	var fires := site.fires
	squad.empty_out()  # First, because anything they were going to build is paid back.
	main.seconds = data.seconds
	main.people_lost = data.people_lost
	site.supplies = data.supplies
	site.rifles = data.rifles
	for item: int in data.tools:
		site.tools[item] = true
	main.get_node("Weather").recall(data.weather)

	player.global_position = data.player.at
	player.rotation.y = data.player.yaw
	player.camera.rotation.x = data.player.pitch
	player.health = data.player.health
	player.owned.assign(data.player.owned)
	player.bullets = data.player.bullets
	player.bombs = data.player.get("bombs", 0)
	player.hold(data.player.tool)

	for i in stations.size():
		if stations[i] is Beacon:
			stations[i].health = data.stations[i].health
		elif stations[i].built != data.stations[i].built:
			stations[i].built = data.stations[i].built
			stations[i]._rebuild_look()
	for i in fires.size():
		var fire: Outpost = fires[i]
		fire.known = data.fires[i].known
		fire.asleep = data.fires[i].asleep
		fire.health = data.fires[i].health
		if fire.built != data.fires[i].built or fire.red != data.fires[i].red:
			fire.built = data.fires[i].built
			fire.red = data.fires[i].red
			fire._rebuild_look()
	for i in site.buildings.size():
		var left: Array = data.buildings[i].loot.duplicate()
		site.buildings[i].known = data.buildings[i].known
		for item: int in site.buildings[i].loot.duplicate():
			if item in left:
				left.erase(item)
			elif item < data.get("kinds", Items.Kind.JETPACK):  # Whatever is newer than the save is still there.
				site.buildings[i].remove(item)

	main.get_node("Scout").seen = data.seen
	main.rival.recall(data.rival, fires)
	main.raids.recall(data.raids)
	for r: Dictionary in data.raiders:
		var raider: Raider = main.raids.spawn(r.at, true, r.get("kind", Raider.Kind.BRAWLER))
		raider.duty = r.duty
		raider.claim = fires[r.claim] if r.claim >= 0 else null
		raider.post = r.post
		raider.stray = r.stray
		raider.den = r.get("den", Vector3.INF)
		raider.haul = r.get("haul", Raider.HAUL)
		raider.stolen = r.get("stolen", 0)
		raider._body.loot = raider.stolen > 0
		if r.get("homeward", false):
			raider.beacon = site.beacon
		if raider.duty == Raider.Duty.RETAKE:
			raider.beacon = raider.claim
		raider.max_health = r.full
		raider.health = r.health
	var people: Array[Worker] = []
	for p: Dictionary in data.people:
		var w := squad.settle(p.at, true)
		w._color = p.color
		if p.armed:
			w.arm()
		w.has_rifle = p.rifle
		w.health = p.health
		w._refresh_look()
		people.append(w)
	# Orders that involve finding a way have to wait for the map.
	while not main.world.is_mapped():
		await main.get_tree().process_frame
	for i in people.size():
		if is_instance_valid(people[i]) and not people[i].dead:
			_resume_order(people[i], data.people[i], stations, fires)


static func _resume_order(w: Worker, p: Dictionary, stations: Array, fires: Array) -> void:
	w.auto = p.auto
	if p.station >= 0 and stations[p.station].free_slots() > 0:
		stations[p.station].assign(w)
	elif p.prey >= 0 and fires[p.prey].red:
		w.attack(fires[p.prey])
	elif p.auto:
		w.dismiss()
	elif p.order == Worker.Order.FOLLOW:
		w.follow()
	else:
		w.go_to(p.target)


## The stations at home, always in the same order.
static func _stations(site: Site) -> Array:
	return site.get_children().filter(func(n) -> bool: return n is Station and not n is Outpost and not n is Building)

