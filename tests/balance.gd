extends SceneTree
## A bot plays one full run and prints how it went. See tests/balance.sh.
## Usage: godot --headless --path . --fixed-fps 60 -s tests/balance.gd -- <strategy> <seed>
## You fight too when raiders come close. FIGHT=0 makes you only watch. WATCH=1 reports
## every 30 seconds. DIFFICULTY=0 is easy and DIFFICULTY=2 is hard.
##
## idle     never touches anything, so people only do what they do by themselves
## grower   adds people, and nothing else
## settler  adds people and lights fires, but never attacks
## rusher   sends everyone at the red camp right away
## guided   does what the marker on screen says, every few seconds, like a person might

const THINK_INTERVAL := 3.0
const TIME_LIMIT := 60 * 45
const TRAVEL_FROM := 150.0        ## The bot uses the map when a fire of yours saves it this much walking.

var main: Node3D
var player: Player
var squad: Squad
var site: Site
var raids: Raids
var world: World
var guide: Guide
var commander: Commander
var strategy := ""
var stand := Vector3(0, 0, 8)
var fights := false
var swing_wait := 0.0
var times_down := 0
var marks: Array[String] = []
var taken := 0
var trips := 0
var rival: Rival


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	strategy = args[0]
	seed(int(args[1]))
	if OS.get_environment("DIFFICULTY"):
		Settings.difficulty = int(OS.get_environment("DIFFICULTY")) as Settings.Difficulty
	root.size = Vector2i(1280, 720)
	World.next_plan = WorldPlan.generate(int(args[1]))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	player = main.get_node("Player")
	squad = main.get_node("Squad")
	site = main.get_node("Site")
	raids = main.get_node("Raids")
	world = main.get_node("World")
	guide = main.get_node("Guide")
	commander = player.get_node("Commander")
	for i in 5:
		await physics_frame
	main.resume()
	for unused: String in ["Hud", "Scout", "Player/Commander"]:  # Nobody's watching or aiming.
		main.get_node(unused).process_mode = Node.PROCESS_MODE_DISABLED
	fights = OS.get_environment("FIGHT") != "0" and strategy != "idle"
	player.knocked_out.connect(func() -> void: times_down += 1)
	for o in site.outposts:
		o.captured.connect(func() -> void: taken += 1)
	rival = main.get_node("Rival")
	rival.camp_taken.connect(func(left: int) -> void: marks.append("camp%d@%.1f(%d)" % [site.camps.size() - left, main.seconds / 60, squad.workers.size()]))
	var think := 0.0
	var report := 0.0
	while not main.over and main.seconds < TIME_LIMIT:
		await physics_frame
		think -= 1.0 / 60
		report -= 1.0 / 60
		if OS.get_environment("WATCH") and report <= 0.0:
			report = 30.0
			_report()
		if not player.down:
			_take_shortcut()
			var at := player.global_position.move_toward(Vector3(stand.x, player.global_position.y, stand.z), 6.0 / 60)
			player.global_position = world.on_ground(at)
			swing_wait -= 1.0 / 60
			if fights and swing_wait <= 0.0:
				_swing()
		if think <= 0.0:
			think = THINK_INTERVAL
			_think()
	var result := "TIME" if not main.over else "WIN" if site.red_camps().is_empty() else "LOSS"
	print("%s %s %s land=%s raids=%d beacon=%d lost=%d people=%d fires=%d red=%d out=%d took=%d trips=%d real=%d minutes=%.1f %s" % [strategy, Settings.DIFFICULTIES[Settings.difficulty], result, args[1],
		raids.number - 1, site.beacon.health, main.people_lost, squad.workers.size(), site.lit_outposts().size() + 1,
		site.red_fires().size(), times_down, taken, trips, Time.get_ticks_msec() / 1000, main.seconds / 60, " ".join(marks)])
	quit()


## Uses the map like you would: to the fire of yours nearest to where it's headed.
func _take_shortcut() -> void:
	var fire := site.nearest_fire(stand)
	if player.global_position.distance_to(stand) - fire.global_position.distance_to(stand) > TRAVEL_FROM and player.travel(fire, squad):
		trips += 1


## Turns to the nearest raider or red fire and hits it, a bit slower than the spear allows.
func _swing() -> void:
	var targets := get_nodes_in_group(&"raiders") + site.red_fires()
	for target: Node3D in targets:
		var to := target.global_position - player.global_position
		if Vector2(to.x, to.z).length() < (Player.FIRE_REACH if target is Outpost else Player.SWING_REACH):
			player.rotation.y = atan2(-to.x, -to.z)
			player.swing()
			swing_wait = 0.8
			return


func _report() -> void:
	var jobs := {}
	for w in squad.workers:
		var job: String = Worker.Doing.keys()[w.doing()]
		jobs[job] = jobs.get(job, 0) + 1
	print("  %4.1f min (%3d s real) raid %d %-9s party %2d raiders %2d | supplies %3d people %2d/%2d fighters %2d | camps %d fires %d red %d beacon %3d | %s | %s" % [
		main.seconds / 60, Time.get_ticks_msec() / 1000, raids.number, Raids.Phase.keys()[raids.phase], raids.raiders_left(),
		get_nodes_in_group(&"raiders").size(), site.supplies, squad.workers.size(), site.room(), squad.fighters().size(),
		site.red_camps().size(), site.lit_outposts().size() + 1, site.red_fires().size(), site.beacon.health, guide.text, jobs])
	if OS.get_environment("WATCH") == "2":
		for r: Raider in raids.party().slice(0, 4):
			print("      raider at %s going for %s (%s, %d m away, health %d), foe %s, moving %.1f, on ground %s, way ends %s" % [r.global_position.round(), r.beacon.title if r.beacon else "-",
				r.beacon.global_position.round() if r.beacon else Vector3.ZERO, r.global_position.distance_to(r.beacon.global_position) if r.beacon else 0.0, r.beacon.health if r.beacon else 0, r.foe, r.velocity.length(), r.is_on_floor(), r._agent.get_final_position().round()])


func _think() -> void:
	stand = Vector3(0, 0, 8)
	match strategy:
		"idle":
			return
		"rusher":
			var camp := site.red_camps()[0]
			if not guide.is_under_attack(camp):
				squad.order_attack(camp, squad.workers.duplicate())
			_go_with(camp)
			return
		"grower", "settler":
			if squad.workers.size() < site.room() and site.supplies >= site.person_price():
				commander.add_person(true)
			elif strategy == "settler" and guide.next_cold_fire():
				_light(guide.next_cold_fire())
		"guided":
			if guide.keys == "E":
				commander.add_person(true)
			elif guide.fire and guide.keys and guide.fire.red:
				squad.order_attack(guide.fire, squad.fighters())
			elif guide.fire and guide.keys:
				_light(guide.fire)
			for fire in site.red_fires():
				if guide.is_under_attack(fire):
					_go_with(fire)
					return
	if guide.text == "Defend" and guide.at.length() < 60.0:
		stand = guide.at
		if site.beacon.health < 120:
			squad.order_free(squad.workers.filter(func(w: Worker) -> bool: return not w.auto))  # Everyone home!


func _light(fire: Outpost) -> void:
	var volunteer := squad.volunteer(fire)
	if volunteer:
		squad.order_station(fire, [volunteer] as Array[Worker])


## A few steps behind the middle of the group.
func _go_with(fire: Outpost) -> void:
	var center := Vector3.ZERO
	var count := 0
	for w in squad.workers:
		if w.is_after(fire):
			center += w.global_position
			count += 1
	if count:
		stand = center / count
