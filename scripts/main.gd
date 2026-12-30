extends Node3D
## Starts, pauses, saves, resumes and ends a run. A saved game loads right away, behind the menu.

static var _skip_intro := false    ## Playing again goes straight into the game.

const SAVE_INTERVAL := 60.0

var over := false
var started := false               ## You've left the menu at least once.
var people_lost := 0
var seconds := 0.0
var _saved := {}                   ## The run to go on with, if there is one.
var _save_clock := SAVE_INTERVAL

@onready var hud: Hud = $Hud
@onready var site: Site = $Site
@onready var raids: Raids = $Raids
@onready var squad: Squad = $Squad
@onready var world: World = $World
@onready var rival: Rival = $Rival


## Runs before the world builds itself. `-- --seed=123` on the command line picks a land.
func _enter_tree() -> void:
	Settings.load_once()
	if Settings.is_real_run():
		SaveGame.on = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and not World.next_plan and not _skip_intro:
			World.next_plan = WorldPlan.generate(arg.trim_prefix("--seed=").to_int())
	if not World.next_plan and not _skip_intro:
		_saved = SaveGame.read()
		if _saved:
			World.next_plan = WorldPlan.generate(_saved.land)


func _ready() -> void:
	# Going to full screen on a Mac runs the game for a moment, right in the middle of this.
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	hud.resume_requested.connect(resume)
	hud.restart_requested.connect(restart)
	hud.new_game_requested.connect(_start_over)
	hud.quit_requested.connect(_close)
	hud.menu.settings_changed.connect(_apply_settings)
	_apply_settings()
	raids.announced.connect(hud.announce)
	raids.beaten_back.connect(_on_raid_beaten)
	rival.announced.connect(hud.announce)
	rival.camp_taken.connect(_on_camp_taken)
	rival.beaten.connect(finish.bind(true))
	hud.map.scout = $Scout
	if Puppet.animate:
		BodyPlans.prepare()
	site.beacon.went_out.connect(finish.bind(false))
	for o in site.fires:
		o.went_out.connect(_on_fire_out.bind(o))
	squad.lost.connect(_on_worker_lost)
	if _saved:
		SaveGame.restore(self, _saved)
		hud.menu.play_text = "Continue"
		hud.menu.has_run = true
	if Settings.tutorial and Settings.is_real_run() and seconds < Tutorial.PATIENCE:
		start_tutorial()
	if _skip_intro:
		resume()
	else:
		_set_the_scene(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.show_pause(true)


## Behind the start menu nothing happens yet, but the fires burn and people move a little.
func _set_the_scene(on: bool) -> void:
	for w in squad.workers:
		w._update_pose()
		w._body.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	$Player.show_hand(not on)
	for fire: Beacon in [site.beacon] + site.fires:
		fire._process(0.0)


func start_tutorial() -> void:
	var tutorial := Tutorial.new(self)
	add_child(tutorial)
	$Guide.tutorial = tutorial
	tutorial.finished.connect(func() -> void: $Guide.tutorial = null)


func _apply_settings() -> void:
	Settings.apply($Player)
	$Sharpness.refresh()


func pause() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if started:
		hud.menu.play_text = "Resume"
		hud.menu.has_run = true
		save()
	hud.show_pause(true)


func resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_pause(false)
	if not started:
		_set_the_scene(false)
	started = true
	Settings.save()


## The game goes on while you look at it.
func open_map() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_map()


func save() -> void:
	_save_clock = SAVE_INTERVAL
	if started and not over:
		SaveGame.write(self)


func finish(won: bool) -> void:
	if over:
		return
	over = true
	SaveGame.forget()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fires := site.lit_outposts().size() + (0 if site.beacon.health == 0 else 1)
	Sounds.play("win" if won else "bad")
	var best := ""
	if won:
		best = "\nNew best time" if Settings.record(seconds) else "\nBest %s" % Settings.clock_text(Settings.best[Settings.difficulty])
	hud.show_end(won, "%d people     %d %s     %s\nLand %d     %s%s" % [
		squad.workers.size(), fires, "fire" if fires == 1 else "fires", Settings.clock_text(seconds),
		world.plan.land_seed, Settings.DIFFICULTIES[Settings.difficulty], best])


func restart(same_land: bool) -> void:
	if hud.has_node("Loading"):
		return
	_skip_intro = true
	if same_land:
		World.next_plan = world.plan
	hud.show_loading()
	await get_tree().process_frame
	await get_tree().process_frame  # Now it's on the screen.
	get_tree().paused = false
	get_tree().reload_current_scene()


func _start_over() -> void:
	SaveGame.forget()
	restart(false)


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		seconds += delta
		_save_clock -= delta
		if _save_clock <= 0.0:
			save()


func _on_worker_lost(_worker: Worker) -> void:
	people_lost += 1


func _on_raid_beaten() -> void:
	hud.announce("Raid beaten")
	Sounds.play("good")
	for w in squad.workers:
		w.cheer()
	save()


func _on_camp_taken(left: int) -> void:
	if left == 0:
		return
	hud.announce("Camp beaten! %d to go" % left)
	Sounds.play("win")
	for w in squad.workers:
		w.cheer()
	save()


## Said just before a fire changes hands, so a red one still counts as theirs here.
func _on_fire_out(fire: Outpost) -> void:
	if not fire.red:
		hud.announce("Fire lost")
		Sounds.play("bad")


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("pause"):
		pause()
	elif event.is_action_pressed("map") and not $Player.down:
		open_map()


## Closing the window: stop the sound first, so nothing is cut off mid-play.
func _close() -> void:
	get_tree().paused = true
	save()
	Settings.save()
	$Sounds.hush()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not over:
		pause()
