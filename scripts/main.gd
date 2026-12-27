extends Node3D
## Starts, pauses, resumes and ends a run. The pause screen doubles as the controls guide.

static var _skip_intro := false    ## Playing again goes straight into the game.

var over := false
var people_lost := 0
var seconds := 0.0

@onready var hud: Hud = $Hud
@onready var site: Site = $Site
@onready var raids: Raids = $Raids
@onready var squad: Squad = $Squad
@onready var world: World = $World
@onready var rival: Rival = $Rival


## Runs before the world builds itself. `-- --seed=123` on the command line picks a land.
func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and not World.next_plan and not _skip_intro:
			World.next_plan = WorldPlan.generate(arg.trim_prefix("--seed=").to_int())


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	hud.resume_requested.connect(resume)
	hud.restart_requested.connect(restart)
	raids.announced.connect(hud.announce)
	raids.beaten_back.connect(_on_raid_beaten)
	rival.announced.connect(hud.announce)
	rival.beaten.connect(finish.bind(true))
	site.beacon.went_out.connect(finish.bind(false))
	for o in site.outposts:
		o.went_out.connect(_on_fire_out.bind(o))
	squad.lost.connect(_on_worker_lost)
	if _skip_intro:
		resume()
	else:
		pause()


func pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_pause(true)


func resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_pause(false)


func finish(won: bool) -> void:
	if over:
		return
	over = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fires := site.lit_outposts().size() + (0 if site.beacon.health == 0 else 1)
	Sounds.play("win" if won else "bad")
	hud.show_end(won, "%d people     %d %s     %d:%02d\nLand %d" % [
		squad.workers.size(), fires, "fire" if fires == 1 else "fires",
		int(seconds / 60.0), int(seconds) % 60, world.plan.land_seed])


func restart(same_land: bool) -> void:
	_skip_intro = true
	if same_land:
		World.next_plan = world.plan
	get_tree().paused = false
	get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		seconds += delta


func _on_worker_lost(_worker: Worker) -> void:
	people_lost += 1


func _on_raid_beaten() -> void:
	hud.announce("Raid beaten")
	Sounds.play("good")
	for w in squad.workers:
		w.cheer()


## Said just before a fire changes hands, so a red one still counts as theirs here.
func _on_fire_out(fire: Outpost) -> void:
	if not fire.red:
		hud.announce("Fire lost")
		Sounds.play("bad")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not get_tree().paused:
		pause()


## Closing the window: stop the sound first, so nothing is cut off mid-play.
func _close() -> void:
	get_tree().paused = true
	$Sounds.hush()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not over:
		pause()
