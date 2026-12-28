class_name Menu
extends Control
## The start and pause screen: a short column of choices on the left, with the land behind
## it. Clicking anywhere else goes back to the game.

signal play_requested
signal new_game_requested
signal quit_requested
signal settings_changed

const WIDTH := 440.0
const KEYS := [
	["W A S D", "move"], ["Shift", "run"], ["Space", "jump, hold to fly with the jetpack"], ["Left click", "hit, shoot, take, light a fire"], ["Right click", "send people, or attack"],
	["1 to 9, 0, -, wheel", "what you hold"], ["E", "add people"], ["Q", "pick your whole mob"], ["G", "pick fighters"],
	["F", "follow me"], ["R", "back to work"], ["M", "map, and all your people"], ["Z", "spyglass"], ["N", "mute"],
]

var play_text := "Play"
var has_run := false               ## There's a game going that a new one would end.

var _pages: Dictionary[String, VBoxContainer] = {}
var _page := ""
var _play: Button
var _new: Button
var _level: Button


func _ready() -> void:
	theme = _make_theme()
	var shade := TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = WIDTH * 2.4
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	fade.gradient.colors = PackedColorArray([Color(0.04, 0.04, 0.05, 0.90), Color(0.04, 0.04, 0.05, 0.70), Color(0.04, 0.04, 0.05, 0.0)])
	shade.texture = fade
	add_child(shade)
	_build_main()
	_build_keys()
	_add_version()
	open("main")


func open(page: String) -> void:
	_page = page
	if page == "settings":
		_build_settings()  # Fresh each time: finishing the tutorial changes one of them.
	for each in _pages:
		_pages[each].visible = each == page
	refresh()


func refresh() -> void:
	_play.text = play_text
	_new.visible = has_run
	_new.text = "New game"
	_level.text = "Difficulty: " + Settings.DIFFICULTIES[Settings.difficulty]


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _page == "main":
			play_requested.emit()
		else:
			open("main")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _page == "main":
			play_requested.emit()
		else:
			open("main")


# --- Pages ---

func _build_main() -> void:
	var page := _add_page("main", "Mob", 64)
	_play = _add_button(page, "Play", func() -> void: play_requested.emit())
	_new = _add_button(page, "New game", _ask_for_new_game)
	_level = _add_button(page, "", func() -> void:
		Settings.difficulty = wrapi(Settings.difficulty + 1, 0, Settings.DIFFICULTIES.size()) as Settings.Difficulty
		settings_changed.emit()
		refresh())
	_add_button(page, "Settings", open.bind("settings"))
	_add_button(page, "Controls", open.bind("keys"))
	_add_button(page, "Quit", func() -> void: quit_requested.emit())


## Starting over ends the game you're in, so it takes two clicks.
func _ask_for_new_game() -> void:
	if _new.text == "New game":
		_new.text = "End this game?"
	else:
		_new.text = "..."
		new_game_requested.emit()


func _build_settings() -> void:
	if _pages.has("settings"):
		_pages["settings"].queue_free()
	var page := _add_page("settings", "Settings", 40)
	_add_slider(page, "Sound", 0.0, 1.0, 0.05, Settings.sound, func(v: float) -> String:
		Settings.sound = v
		return "%d%%" % roundi(v * 100))
	_add_slider(page, "Mouse speed", 0.2, 3.0, 0.1, Settings.mouse, func(v: float) -> String:
		Settings.mouse = v
		return "%.1f" % v)
	_add_slider(page, "View angle", 50.0, 85.0, 1.0, Settings.view, func(v: float) -> String:
		Settings.view = v
		return "%d°" % roundi(v))
	_add_choice(page, "Detail", Settings.DETAILS, Settings.detail, func(i: int) -> void: Settings.detail = i as Settings.Detail)
	_add_choice(page, "Full screen", ["Off", "On"], int(Settings.fullscreen), func(i: int) -> void: Settings.fullscreen = i == 1)
	_add_choice(page, "Tutorial next game", ["Off", "On"], int(Settings.tutorial), func(i: int) -> void: Settings.tutorial = i == 1)
	_add_button(page, "Back", open.bind("main"))


func _build_keys() -> void:
	var page := _add_page("keys", "Controls", 40)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 9)
	page.add_child(grid)
	for row: Array in KEYS:
		_add_label(grid, row[0], 18).modulate = Worker.ACCENT
		_add_label(grid, row[1], 18)
	_add_button(page, "Back", open.bind("main"))


## In the corner, so people can say which one they're playing.
func _add_version() -> void:
	var label := _add_label(self, str(ProjectSettings.get_setting("application/config/version")), 15)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	label.modulate = Color(1, 1, 1, 0.45)


# --- Pieces ---

func _add_page(page_name: String, heading: String, big: int) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	page.offset_left = 80.0
	page.offset_right = 80.0 + WIDTH
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 10)
	add_child(page)
	_pages[page_name] = page
	_add_label(page, heading, big)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14.0
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(gap)
	return page


func _add_label(parent: Control, text: String, big: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", big)
	parent.add_child(label)
	return label


func _add_button(page: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		Sounds.play("yes", Vector3.INF, -10.0)
		pressed.call())
	page.add_child(button)
	return button


func _add_row(page: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(row)
	var label := _add_label(row, text, 20)
	label.custom_minimum_size = Vector2(210, 40)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row


func _add_slider(page: Control, text: String, low: float, high: float, step: float, now: float, changed: Callable) -> void:
	var row := _add_row(page, text)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = now
	slider.custom_minimum_size = Vector2(180, 40)
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)
	var shown := _add_label(row, changed.call(now), 20)
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slider.value_changed.connect(func(v: float) -> void:
		shown.text = changed.call(v)
		settings_changed.emit())


## A button that goes to the next option each time you click it.
func _add_choice(page: Control, text: String, options: Array[String], now: int, changed: Callable) -> void:
	var row := _add_row(page, text)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	button.text = options[now]
	button.set_meta("now", now)
	row.add_child(button)
	button.pressed.connect(func() -> void:
		var next: int = (int(button.get_meta("now")) + 1) % options.size()
		button.set_meta("now", next)
		button.text = options[next]
		changed.call(next)
		settings_changed.emit())


func _make_theme() -> Theme:
	var made := Theme.new()
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(1, 1, 1, 0.0)
	plain.content_margin_left = 0.0
	plain.content_margin_right = 14.0
	plain.content_margin_top = 5.0
	plain.content_margin_bottom = 5.0
	plain.set_corner_radius_all(6)
	var lit := plain
	for state: String in ["normal", "disabled"]:
		made.set_stylebox(state, "Button", plain)
	for state: String in ["hover", "pressed"]:
		made.set_stylebox(state, "Button", lit)
	made.set_font_size("font_size", "Button", 26)
	made.set_color("font_color", "Button", Color.WHITE)
	made.set_color("font_hover_color", "Button", Worker.ACCENT)
	made.set_color("font_pressed_color", "Button", Worker.ACCENT)
	return made
