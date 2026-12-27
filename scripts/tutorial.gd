class_name Tutorial
extends Node
## A few short steps at the start of your first game. Each one is done by doing it. The
## guide shows them in place of its own advice, and the first raid waits until you're ready.

signal finished

enum { LOOK, WALK, ADD, PICK, SEND, FREE, HIT, HOUSE, GOAL, DONE }

const PATIENCE := 240.0            ## After this long, raids start whether you're ready or not.
const GOAL_TIME := 7.0

var step := LOOK
var _main: Node3D
var _player: Player
var _turned := 0.0
var _walked := 0.0
var _people := 0
var _time := 0.0
var _goal_left := GOAL_TIME
var _last_view := Vector2.INF
var _last_place := Vector3.INF


func _init(main: Node3D) -> void:
	name = "Tutorial"
	_main = main
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	_player = _main.get_node("Player")
	_people = _main.squad.workers.size()
	_main.raids.waiting = true


func _process(delta: float) -> void:
	_time += delta
	if _time > PATIENCE:
		_main.raids.waiting = false
	var view := Vector2(_player.rotation.y, _player.camera.rotation.x)
	if _last_view != Vector2.INF:
		_turned += absf(angle_difference(view.x, _last_view.x)) + absf(view.y - _last_view.y)
		_walked += Vector2(_player.global_position.x - _last_place.x, _player.global_position.z - _last_place.z).length()
	_last_view = view
	_last_place = _player.global_position
	if step == GOAL:
		_goal_left -= delta
	if _is_done():
		step += 1
		_turned = 0.0
		_walked = 0.0
		Sounds.play("yes", Vector3.INF, -6.0)
		if step == DONE:
			finish()


func _is_done() -> bool:
	var workers: Array[Worker] = _main.squad.workers
	match step:
		LOOK: return _turned > 1.6
		WALK: return _walked > 8.0
		ADD: return workers.size() > _people
		PICK: return _main.squad.selection().size() >= 3
		SEND: return workers.any(func(w: Worker) -> bool: return not w.auto)
		FREE: return workers.all(func(w: Worker) -> bool: return w.auto)
		HIT: return _player.just_swung()
		HOUSE: return _player.owned.size() > 1 or _house() == null
		GOAL: return _goal_left <= 0.0
	return false


## The nearest house with something in it for you.
func _house() -> Building:
	return _main.site.nearest_gift(_main.site.beacon.global_position)


## Fills in what the guide should say.
func advise(guide: Guide) -> void:
	match step:
		LOOK: guide.say("Look around", "mouse")
		WALK: guide.say("Walk", "W A S D")
		ADD: guide.say("Add people", "E")
		PICK: guide.say("Pick your whole mob", "Q")
		SEND: guide.say("Send them there", "right click")
		FREE: guide.say("Back to their own work", "R")
		HIT: guide.say("Hit", "left click")
		HOUSE: guide.say("Go in and take what's inside", "", _house().mark_point())
		GOAL: guide.say("Keep your fire lit. Beat all %d red camps." % _main.site.camps.size(), "")
	guide.hint = "Tab  skip"


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	step = DONE
	set_process(false)
	_main.raids.waiting = false
	Settings.tutorial = false
	Settings.save()
	finished.emit()
	queue_free()
