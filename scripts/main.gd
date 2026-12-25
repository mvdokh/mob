extends Node3D
## Starts, pauses, resumes and ends a run. The pause screen doubles as the controls guide.

static var _skip_intro := false    ## Playing again goes straight into the game.

var over := false
var people_lost := 0

@onready var hud: Hud = $Hud
@onready var site: Site = $Site
@onready var raids: Raids = $Raids
@onready var squad: Squad = $Squad
@onready var world: World = $World


## Runs before the world builds itself. `-- --seed=123` on the command line picks a land.
func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and not World.next_plan and not _skip_intro:
			World.next_plan = WorldPlan.generate(arg.trim_prefix("--seed=").to_int())


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud.resume_requested.connect(resume)
	hud.restart_requested.connect(restart)
	raids.announced.connect(hud.announce)
	raids.won.connect(finish.bind(true))
	site.beacon.went_out.connect(finish.bind(false))
	squad.lost.connect(_on_worker_lost)
	$Scout.found.connect(_on_outpost_found)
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
	var beaten := Raids.RAIDS.size() if won else raids.number - 1
	hud.show_end(won, "%d/%d raids          Land %d" % [beaten, Raids.RAIDS.size(), world.plan.land_seed])


func restart(same_land: bool) -> void:
	_skip_intro = true
	if same_land:
		World.next_plan = world.plan
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_worker_lost(worker: Worker) -> void:
	people_lost += 1
	hud.announce("%d fell" % worker.number)


func _on_outpost_found(outpost: Outpost) -> void:
	hud.announce(outpost.title)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not get_tree().paused:
		pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not over:
		pause()
