class_name Sounds
extends Node
## Everything you hear. Any script can call Sounds.play("hit", where). The wind, birds and
## sea change with where you stand, the hour and the weather, and every burning fire crackles.
## The files come from tools/make_sounds.py.

const VOICES := 20                 ## How many sounds can play at once in the world.
const FAR := 45.0                  ## Farther than this, small sounds aren't worth a voice.
const LISTEN_INTERVAL := 0.4
const SEA_REACH := 60.0
## How many versions there are of sounds you hear often, so they don't get monotonous.
const VERSIONS := {"step": 4, "hit": 3, "chop": 2, "hammer": 2, "dig": 2}

static var enabled := DisplayServer.get_name() != "headless"
static var played := {}            ## How often each sound has been asked for. For tests.
static var _me: Sounds
static var _streams := {}

@export var world: World
@export var weather: Weather

var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _flat: Array[AudioStreamPlayer] = []
var _next_flat := 0
var _wind: AudioStreamPlayer
var _birds: AudioStreamPlayer
var _sea: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _night: AudioStreamPlayer
var _listen_clock := 0.0
var _near_sea := 0.0
var _in_woods := 0.0


## Plays a sound at a place, or straight in your ears without one.
static func play(sound: String, at := Vector3.INF, volume := 0.0, carry := 6.0) -> void:
	if enabled and is_instance_valid(_me) and _me.is_inside_tree():
		_me._play(sound, at, volume, carry)


## A crackling voice for one fire, which switches it on and off.
static func crackle() -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.add_to_group(&"voices")
	if enabled:
		voice.stream = _loop("fire")
	voice.unit_size = 5.0
	voice.max_distance = 45.0
	voice.volume_db = -2.0
	voice.position.y = 2.0
	return voice


## The roar of your jetpack. Set its volume to switch it on and off.
static func roar() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.add_to_group(&"voices")
	if enabled:
		voice.stream = _loop("jet")
	voice.volume_db = -60.0
	return voice


static func _stream(file: String) -> AudioStreamWAV:
	if not _streams.has(file):
		_streams[file] = load("res://sounds/%s.wav" % file)
	return _streams[file]


static func _loop(file: String) -> AudioStreamWAV:
	var stream := _stream(file)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _enter_tree() -> void:
	_me = self


func _exit_tree() -> void:
	hush()


## Stops everything. The sound card needs a moment to let go of what it was playing, so
## call this shortly before closing the game.
func hush() -> void:
	set_process(false)
	for voice in get_tree().get_nodes_in_group(&"voices"):
		voice.stop()
		voice.stream = null
	_streams.clear()


func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()  # Big fights stay below the point of distortion.
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		voice.add_to_group(&"voices")
		voice.attenuation_filter_cutoff_hz = 6000.0  # Distance dulls sounds.
		add_child(voice)
		_voices.append(voice)
	for i in 5:
		var voice := AudioStreamPlayer.new()
		voice.add_to_group(&"voices")
		add_child(voice)
		_flat.append(voice)
	_wind = _add_ambience("wind")
	_birds = _add_ambience("birds")
	_sea = _add_ambience("sea")
	_rain = _add_ambience("rain")
	_night = _add_ambience("night")


func _add_ambience(file: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = _loop(file)
	voice.process_mode = Node.PROCESS_MODE_PAUSABLE
	voice.volume_db = -60.0
	voice.add_to_group(&"voices")
	add_child(voice)
	voice.play(randf() * 5.0)
	return voice


func _play(sound: String, at: Vector3, volume: float, carry: float) -> void:
	played[sound] = played.get(sound, 0) + 1
	var file := sound + str(randi_range(1, VERSIONS[sound])) if VERSIONS.has(sound) else sound
	if at == Vector3.INF:
		var ear := _flat[_next_flat]
		_next_flat = (_next_flat + 1) % _flat.size()
		ear.stream = _stream(file)
		ear.volume_db = volume
		ear.play()
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_to(at) > FAR * maxf(1.0, carry / 6.0):
		return
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _stream(file)
	voice.global_position = at
	voice.volume_db = volume
	voice.unit_size = carry
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.play()


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	_listen_clock -= delta
	if _listen_clock <= 0.0:
		_listen_clock = LISTEN_INTERVAL
		_near_sea = _closeness_to_sea(camera.global_position)
		_in_woods = 1.0 if world.biome_at(camera.global_position) == WorldPlan.Biome.FOREST else 0.45
	var height := clampf((camera.global_position.y - world.plan.sea_level) / 30.0, 0.0, 1.0)
	var calm := (1.0 - _near_sea) * (1.0 - weather.rain) * (1.0 - 0.6 * Weather.mist)
	_blend(_wind, lerpf(0.22, 0.70, height) * (1.0 + 0.5 * weather.rain - 0.5 * Weather.mist), delta)
	_blend(_birds, _in_woods * calm * (1.0 - Weather.dark) * 0.55, delta)
	_blend(_night, calm * Weather.dark * 0.45, delta)
	_blend(_rain, weather.rain * 0.60, delta)
	_blend(_sea, _near_sea * 0.75, delta)


func _blend(voice: AudioStreamPlayer, loudness: float, delta: float) -> void:
	var now := db_to_linear(voice.volume_db)
	voice.volume_db = linear_to_db(maxf(0.001, lerpf(now, loudness, 1.0 - exp(-delta * 1.5))))


## 1 at the water's edge, 0 out of earshot.
func _closeness_to_sea(from: Vector3) -> float:
	if world.plan.sea_level < -500.0:
		return 0.0
	var reach := 0.0
	while reach < SEA_REACH:
		reach += 6.0
		for i in 10:
			var angle := TAU * i / 10.0
			if world.plan.height_at(from.x + sin(angle) * reach, from.z + cos(angle) * reach) < world.plan.sea_level:
				return pow(1.0 - reach / (SEA_REACH + 6.0), 1.5)
	return 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
