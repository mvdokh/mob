class_name Hud
extends CanvasLayer
## Everything drawn over the game: raids, supplies, the roster, short notices and endings.

signal resume_requested
signal restart_requested(same_land: bool)

const TOO_DEAR := Color(1, 0.45, 0.35)
const END_CLICK_DELAY := 1.0       ## So a click meant for the fight doesn't skip the ending.

@export var squad: Squad
@export var commander: Commander
@export var site: Site
@export var raids: Raids

var _message_tween: Tween
var _announce_tween: Tween
var _alarm_tween: Tween
var _end_shown_at := 0

@onready var _roster: VBoxContainer = $Play/Roster
@onready var _hint: Label = $Play/Hint
@onready var _message: Label = $Play/Message
@onready var _announcement: Label = $Play/Announcement
@onready var _hurt: TextureRect = $Play/Hurt
@onready var _dark: ColorRect = $Play/Dark
@onready var _bar: ColorRect = $Play/BeaconBar
@onready var _fill: ColorRect = $Play/BeaconBar/Fill
@onready var _pause: Control = $Pause
@onready var _end: Control = $End


func _ready() -> void:
	_message.modulate.a = 0.0
	_announcement.modulate.a = 0.0
	_end.visible = false
	_dark.modulate.a = 0.0
	$Play/Stock.site = site
	$Play/Stock.squad = squad
	$Play/RaidBar.raids = raids
	commander.refused.connect(show_message)
	squad.roster_changed.connect(_rebuild_roster)
	site.beacon.damaged.connect(_flash_bar)
	_pause.gui_input.connect(_on_pause_input)
	_end.gui_input.connect(_on_end_input)
	_rebuild_roster()


func show_pause(paused: bool) -> void:
	_pause.visible = paused
	$Play.visible = not paused


func show_end(won: bool, summary: String) -> void:
	$Play.visible = false
	_pause.visible = false
	_end.visible = true
	_end_shown_at = Time.get_ticks_msec()
	$End/Box/Title.text = "The beacon held" if won else "The beacon went out"
	$End/Box/Summary.text = summary


## Why an order didn't work, under the crosshair.
func show_message(text: String) -> void:
	_message.text = text
	_message_tween = _show_briefly(_message, _message_tween, 1.0)


## News about the site, near the top.
func announce(text: String) -> void:
	_announcement.text = text
	_announce_tween = _show_briefly(_announcement, _announce_tween, 2.5)


func _show_briefly(label: Label, old: Tween, seconds: float) -> Tween:
	if old:
		old.kill()
	label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(label, "modulate:a", 0.0, 0.4)
	return tween


func _flash_bar() -> void:
	if _alarm_tween:
		_alarm_tween.kill()
	_fill.color = Color(1, 0.25, 0.15)
	_alarm_tween = create_tween()
	_alarm_tween.tween_property(_fill, "color", Worker.ACCENT, 0.6)


func _rebuild_roster() -> void:
	for chip in _roster.get_children():
		_roster.remove_child(chip)
		chip.queue_free()
	var mob := MobChip.new()
	mob.squad = squad
	_roster.add_child(mob)
	for w in squad.workers:
		var chip := WorkerChip.new()
		chip.worker = w
		chip.camera = commander.camera
		_roster.add_child(chip)


func _process(delta: float) -> void:
	_hint.visible = commander.can_call_settler() and squad.workers.size() < site.room()
	_hint.text = "E   new person   %d" % Beacon.SETTLER_COST
	_hint.modulate = Color.WHITE if site.supplies >= Beacon.SETTLER_COST else TOO_DEAR
	_fill.anchor_right = float(site.beacon.health) / Beacon.MAX_HEALTH
	var you := commander.player
	_hurt.modulate.a = 1.0 - float(you.health) / Player.MAX_HEALTH
	_dark.modulate.a = move_toward(_dark.modulate.a, 0.85 if you.down else 0.0, delta * 2.0)


func _on_pause_input(event: InputEvent) -> void:
	if _is_click(event):
		_pause.accept_event()
		resume_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if _end.visible and event.is_action_pressed("order_hold"):  # R, for "retry".
		_play_again(true)


func _play_again(same_land: bool) -> void:
	if Time.get_ticks_msec() - _end_shown_at < END_CLICK_DELAY * 1000:
		return
	$End/Box/Again.text = "..."
	await get_tree().process_frame
	await get_tree().process_frame
	restart_requested.emit(same_land)


func _on_end_input(event: InputEvent) -> void:
	if _is_click(event):
		_end.accept_event()
		_play_again(false)


func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
