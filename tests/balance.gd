extends SceneTree
## A bot plays one full run and prints how it went. See tests/balance.sh.
## Usage: godot --headless --path . --fixed-fps 60 -s tests/balance.gd -- <strategy> <seed>
## The seed picks both the land and the order raids come in.
## You fight too, except in the first three. FIGHT=0 makes you only watch.
##
## idle     never gives an order
## turtle   two spears, everyone at the beacon, no economy
## greedy   farms and calls settlers, never arms anyone
## blind    good economy and spears, but ignores the smoke and stays home
## steady   the same, but meets each raid on the smoke side, with you beside them
## towers   steady, with some of the money going to towers
## claimer  casual, but also lights the three nearest outposts
## casual   steady, but only does something every few seconds, more like a person

const THINK_INTERVAL := 0.5
const CASUAL_INTERVAL := 4.0
const TIME_LIMIT := 60 * 20
const STALL_LIMIT := 210.0  ## No raid should take longer than this, even with long walks between fires.

var main: Node3D
var player: Player
var squad: Squad
var site: Site
var raids: Raids
var strategy := ""
var stand := Vector3(0, 0, 8)
var sheltering: Array[Worker] = []
var fights := false
var swing_wait := 0.0
var times_down := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	strategy = args[0]
	root.size = Vector2i(1280, 720)
	World.next_plan = WorldPlan.generate(int(args[1]))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	player = main.get_node("Player")
	squad = main.get_node("Squad")
	site = main.get_node("Site")
	raids = main.get_node("Raids")
	raids.rng.seed = int(args[1])
	for i in 5:
		await physics_frame
	main.resume()
	for unused: String in ["Hud", "Scout", "Player/Commander"]:  # Nobody's watching or aiming.
		main.get_node(unused).process_mode = Node.PROCESS_MODE_DISABLED
	var seconds := 0.0
	var think := 0.0
	var watch := OS.get_environment("WATCH") != ""
	var fighting := 0.0
	fights = not strategy in ["idle", "turtle", "greedy"] and OS.get_environment("FIGHT") != "0"
	player.knocked_out.connect(func() -> void: times_down += 1)
	while not main.over and seconds < TIME_LIMIT and fighting < STALL_LIMIT:
		if watch and fmod(seconds, 30.0) < 1.0 / 60:
			_report(seconds)
		await physics_frame
		seconds += 1.0 / 60
		think -= 1.0 / 60
		fighting = fighting + 1.0 / 60 if raids.phase == Raids.Phase.FIGHT else 0.0
		if not player.down:
			player.global_position = player.global_position.move_toward(stand, 5.0 / 60)
			swing_wait -= 1.0 / 60
			if fights and swing_wait <= 0.0:
				_swing()
		if think <= 0.0:
			think = CASUAL_INTERVAL if strategy in ["casual", "claimer"] else THINK_INTERVAL
			_think()
	var won := raids.phase == Raids.Phase.OVER
	if not main.over and not won:
		var where := get_nodes_in_group(&"raiders").map(func(r: Raider) -> Vector3: return r.global_position.round())
		print("%s STALLED LOSS land=%s raid=%d raiders=%s" % [strategy, args[1], raids.number, where])
		quit()
		return
	print("%s %s land=%s beaten=%d beacon=%d lost=%d people=%d out=%d minutes=%.1f" % [strategy, "WIN" if won else "LOSS", args[1],
		5 if won else raids.number - 1, site.beacon.health, main.people_lost, squad.workers.size(), times_down, seconds / 60])
	quit()


## Turns to the nearest raider and hits it, a bit slower than the spear allows.
func _swing() -> void:
	for raider: Raider in get_nodes_in_group(&"raiders"):
		var to := raider.global_position - player.global_position
		if Vector2(to.x, to.z).length() < Player.SWING_REACH:
			player.rotation.y = atan2(-to.x, -to.z)
			player.swing()
			swing_wait = 0.8
			return


func _report(seconds: float) -> void:
	var where := get_nodes_in_group(&"raiders").map(func(r: Raider) -> String:
		return "%s->%s v%.1f" % [r.global_position.round(), r.foe.title if r.foe is Beacon else r.foe, r.velocity.length()])
	print("  %4d s real %.1f s  %s  supplies %d people %d  %s" % [seconds, Time.get_ticks_msec() / 1000.0, "raid %d %s" % [raids.number, Raids.Phase.keys()[raids.phase]], site.supplies, squad.workers.size(), "lit %d armed %d raiders %d " % [site.room() - Site.HOME_ROOM, squad.workers.filter(func(w: Worker) -> bool: return w.armed).size(), where.size()] + ("" if OS.get_environment("WATCH") == "2" else str(where))])


func _think() -> void:
	match strategy:
		"idle": return
		"turtle":
			_arm_up_to(2)
			_guard(Vector3(0, 0, 4))
		"greedy":
			_run_farms(4)
			_grow()
		"blind":
			_run_farms(2 if squad.workers.size() < 7 else 4)
			_arm_up_to(9)
			_grow()
			_guard(Vector3(0, 0, 5))
		"steady", "towers", "casual", "claimer":
			_run_farms(2 if squad.workers.size() < 7 else 4)
			if strategy == "towers" and raids.number >= 2 and not _man_towers(2):
				_guard(_front())
				stand = _front() * 0.7
				return  # Saving up for a tower.
			if strategy == "claimer" and raids.phase == Raids.Phase.CALM:
				_claim(3)
			_arm_up_to(9)
			_grow()
			_guard(_front())
			stand = _front() * 0.7
			_pull_back_farmers()


## Ten meters out toward the nearest raiders, or the smoke, or home when it's calm.
func _front() -> Vector3:
	var toward := Vector3.ZERO
	if raids.phase == Raids.Phase.GATHERING:
		toward = raids.camps[0] if raids.camps.size() == 1 else Vector3.ZERO
	elif raids.phase == Raids.Phase.FIGHT:
		var nearest := INF if raids.camps.size() == 1 else 24.0
		for r: Raider in get_nodes_in_group(&"raiders"):
			if r.global_position.length() < nearest:
				nearest = r.global_position.length()
				toward = r.global_position
	return toward.normalized() * 8.0 if toward != Vector3.ZERO else Vector3(0, 0, 5)


func _free_hands() -> Array[Worker]:
	return squad.workers.filter(func(w: Worker) -> bool: return not w.armed and not w.station and not w in sheltering)


func _send(who: Array[Worker], station: Station) -> void:
	for w in squad.workers:
		w.selected = w in who
	squad.order_station(station)


func _run_farms(farmers: int) -> void:
	if raids.phase != Raids.Phase.FIGHT:
		sheltering.clear()
	for farm_name: String in ["Farm", "Farm2"]:
		var farm: Farm = site.get_node(farm_name)
		var hands := _free_hands()
		if farmers <= 0 or hands.is_empty():
			return
		if not farm.built and farm.crew.is_empty() and site.supplies < farm.cost:
			return
		var want := mini(farm.free_slots(), farmers - farm.crew.size())
		if want > 0:
			_send(hands.slice(0, want), farm)
		farmers -= 2


func _arm_up_to(count: int) -> void:
	var armory: Armory = site.get_node("Armory")
	var armed := squad.workers.filter(func(w: Worker) -> bool: return w.armed).size() + armory.crew.size()
	var hands := _free_hands()
	if armed < count and not hands.is_empty() and site.supplies >= Armory.SPEAR_COST and armory.free_slots() > 0:
		_send(hands.slice(0, 1), armory)


func _grow() -> void:
	if site.supplies >= Beacon.SETTLER_COST and squad.workers.size() < site.room() and _free_hands().is_empty():
		site.spend(Beacon.SETTLER_COST)
		squad.settle(Vector3(0, 0, 4))


## Sends a spare hand, or a farmer, to light the nearest cold outposts, one at a time.
func _claim(count: int) -> void:
	var nearest := site.outposts.duplicate()
	nearest.sort_custom(func(a: Outpost, b: Outpost) -> bool: return a.global_position.length() < b.global_position.length())
	for o: Outpost in nearest.slice(0, count):
		if o.is_lit():
			for w in o.crew.duplicate():
				w.go_to(Vector3(0, 0, 5))  # Lit, so come home.
			continue
		if not o.crew.is_empty() or site.supplies < o.price():
			return
		var hands := _free_hands()
		if hands.is_empty():
			hands = squad.workers.filter(func(w: Worker) -> bool: return w.station is Farm)
		if not hands.is_empty():
			_send(hands.slice(0, 1), o)
		return


## Returns false while there's still a tower to build or fill.
func _man_towers(count: int) -> bool:
	var done := true
	for tower_name: String in ["Tower1", "Tower3"].slice(0, count):
		var tower: Watchtower = site.get_node(tower_name)
		var hands := _free_hands()
		if not tower.crew.is_empty():
			continue
		done = false
		if hands.is_empty():
			_grow()
		elif tower.built or site.supplies >= tower.cost:
			_send(hands.slice(0, 1), tower)
	return done


## Moves everyone not working, but only when the spot really changes, like a player would.
func _guard(point: Vector3) -> void:
	var movers := squad.workers.filter(func(w: Worker) -> bool:
		return (w.armed or strategy == "turtle") and not w.station and not w.foe and w.target.distance_to(point) > 4.0)
	if movers.is_empty():
		return
	for w in squad.workers:
		w.selected = w in movers
	squad.order_go(point)


func _pull_back_farmers() -> void:
	for w in squad.workers:
		if w.station is Farm:
			for r: Raider in get_nodes_in_group(&"raiders"):
				if r.global_position.distance_to(w.global_position) < 9.0:
					w.go_to(-r.global_position.normalized() * 4.0)
					sheltering.append(w)
					break
