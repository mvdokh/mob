class_name Hud
extends CanvasLayer
## Everything drawn over the game: the score, supplies, your people, short notices and endings.

signal resume_requested
signal new_game_requested
signal quit_requested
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
var map := Map.new()

@onready var _hint: Label = $Play/Hint
@onready var _aim: Label = $Play/Aim
@onready var _message: Label = $Play/Message
@onready var _announcement: Label = $Play/Announcement
@onready var _hurt: TextureRect = $Play/Hurt
@onready var _dark: ColorRect = $Play/Dark
@onready var _bar: ColorRect = $Play/BeaconBar
@onready var _fill: ColorRect = $Play/BeaconBar/Fill
@onready var menu: Menu = $Pause
@onready var _end: Control = $End



func _ready() -> void:
	_message.modulate.a = 0.0
	_announcement.modulate.a = 0.0
	_end.visible = false
	_dark.modulate.a = 0.0
	map.site = site
	map.squad = squad
	map.raids = raids
	map.player = commander.player
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(map)
	move_child(map, menu.get_index())
	map.closed.connect(resume_requested.emit)
	commander.player.traveled.connect(func() -> void: _dark.modulate.a = 1.0)
	$Play/Stock.site = site
	$Play/Stock.squad = squad
	$Play/People.site = site
	$Play/People.squad = squad
	$Play/Belt.player = commander.player
	$Play/Score.raids = raids
	$Play/Score.site = site
	commander.refused.connect(show_message)
	commander.player.collected.connect(_on_found)
	site.found.connect(_on_found)
	site.beacon.damaged.connect(_flash_bar)
	menu.play_requested.connect(resume_requested.emit)
	menu.new_game_requested.connect(new_game_requested.emit)
	menu.quit_requested.connect(quit_requested.emit)
	_end.gui_input.connect(_on_end_input)


## Covers everything. A new island takes a few seconds, and nothing moves meanwhile.
func show_loading() -> void:
	var cover := ColorRect.new()
	cover.name = "Loading"
	cover.color = Color(0.05, 0.07, 0.09)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	var words := Label.new()
	words.text = "Loading"
	words.add_theme_font_size_override("font_size", 34)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(words)
	add_child(cover)


func show_map() -> void:
	map.open()
	$Play/Crosshair.visible = false


func show_pause(paused: bool) -> void:
	map.put_away()
	$Play/Crosshair.visible = true
	menu.visible = paused
	menu.open("main")
	$Play.visible = not paused


func show_end(won: bool, summary: String) -> void:
	map.put_away()
	$Play.visible = false
	menu.visible = false
	_end.visible = true
	_end_shown_at = Time.get_ticks_msec()
	$End/Box/Title.text = "You win" if won else "Your fire went out"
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


func _process(delta: float) -> void:
	_hint.visible = not squad.selection().is_empty()
	_show_aim()
	_fill.anchor_right = float(site.beacon.health) / Beacon.MAX_HEALTH
	var you := commander.player
	_hurt.modulate.a = 1.0 - float(you.health) / Player.MAX_HEALTH
	_dark.modulate.a = move_toward(_dark.modulate.a, 0.85 if you.down else 0.0, delta * 2.0)


func _on_found(item: int) -> void:
	announce(Items.title(item))


## The name and price of what you're pointing at. Red means you can't afford it yet.
func _show_aim() -> void:
	if commander.aimed_pickup:
		_aim.visible = true
		_aim.text = commander.aimed_pickup.label() + "\nLeft click to take it"
		_aim.modulate = Worker.ACCENT
		return
	var station := commander.aim_station
	_aim.visible = station != null
	if station:
		var fire := station as Outpost
		_aim.text = station.label()
		_aim.modulate = Worker.ACCENT if station.is_affordable() else TOO_DEAR
		if fire and fire.red:
			_aim.modulate = Worker.ACCENT if commander.guide.is_strong_enough(fire) else TOO_DEAR
		elif fire and fire.is_affordable() and commander.player.cold_fire_in_reach() == fire:
			_aim.text = fire.title + "\nLeft click to light it"


func _unhandled_key_input(event: InputEvent) -> void:
	if _end.visible and event.is_action_pressed("order_hold"):  # R, for "retry".
		_play_again(true)
	elif _end.visible and event.is_action_pressed("pause"):
		quit_requested.emit()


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
