class_name Settings
## What you chose in the settings menu, kept between games. Scripts that drive the game,
## like the tests, never read or write your real settings or your saved game.

enum Detail { AUTO, LOW, MEDIUM, HIGH }
enum Difficulty { EASY, NORMAL, HARD }

const PATH := "user://settings.cfg"
const DETAILS: Array[String] = ["Auto", "Low", "Medium", "High"]
const DIFFICULTIES: Array[String] = ["Easy", "Normal", "Hard"]
const STRENGTH: Array[float] = [0.55, 1.0, 1.12]  ## How many raiders and camp guards come, by difficulty.
const KINDS_LATER: Array[int] = [2, 0, 0]          ## Raids before each new kind of raider shows up, on top of the usual.

static var sound := 0.8
static var mouse := 1.0            ## Multiplies how fast the view turns.
static var view := 62.0            ## Degrees from the top of the screen to the bottom.
static var detail := Detail.AUTO
static var fullscreen := false
static var tutorial := true        ## Shown in the next game, until you finish or skip it.
static var difficulty := Difficulty.NORMAL
static var best: Array[float] = [0.0, 0.0, 0.0]  ## Your fastest win in seconds, by difficulty. 0 if none.
static var _loaded := false


## A person started the game, not a script.
static func is_real_run() -> bool:
	return DisplayServer.get_name() != "headless" and Engine.get_main_loop().get_script() == null


static func load_once() -> void:
	if _loaded or not is_real_run():
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	sound = clampf(float(file.get_value("settings", "sound", sound)), 0.0, 1.0)
	mouse = clampf(float(file.get_value("settings", "mouse", mouse)), 0.2, 3.0)
	view = clampf(float(file.get_value("settings", "view", view)), 45.0, 85.0)
	detail = clampi(int(file.get_value("settings", "detail", detail)), 0, DETAILS.size() - 1) as Detail
	fullscreen = bool(file.get_value("settings", "fullscreen", fullscreen))
	tutorial = bool(file.get_value("settings", "tutorial", tutorial))
	difficulty = clampi(int(file.get_value("settings", "difficulty", difficulty)), 0, DIFFICULTIES.size() - 1) as Difficulty
	for i in best.size():
		best[i] = maxf(0.0, float(file.get_value("best", DIFFICULTIES[i], 0.0)))


static func save() -> void:
	if not is_real_run():
		return
	var file := ConfigFile.new()
	for entry: Array in [["sound", sound], ["mouse", mouse], ["view", view], ["detail", detail], ["fullscreen", fullscreen], ["tutorial", tutorial], ["difficulty", difficulty]]:
		file.set_value("settings", entry[0], entry[1])
	for i in best.size():
		file.set_value("best", DIFFICULTIES[i], best[i])
	file.save(PATH)


## How many of `count` raiders or guards there are at this difficulty.
static func scaled(count: int) -> int:
	return maxi(1, roundi(count * STRENGTH[difficulty]))


## Remembers a win. True if it's your fastest one at this difficulty.
static func record(seconds: float) -> bool:
	if best[difficulty] > 0.0 and best[difficulty] <= seconds:
		return false
	best[difficulty] = seconds
	save()
	return true


static func clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds / 60.0), int(seconds) % 60]


## Puts every choice into effect.
static func apply(player: Player) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(sound, 0.0001)))
	player.mouse_speed = mouse
	player.view = view
	if not is_real_run():
		return
	var window := player.get_window()
	if fullscreen != (window.mode == Window.MODE_FULLSCREEN):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_MAXIMIZED
