class_name Sharpness
extends Node
## Keeps the game smooth on any screen. It starts at a detail level that suits the window's
## size. When the game can't keep up, say in a big battle, it gives up the finest light
## first, then lowers the sharpness a step at a time. The light comes back once it's calm.

const GOOD_HEIGHT := 1000.0        ## Rows of pixels worth drawing in full.
const LOWEST := 0.5
const STEP := 0.08
const SLOW := 50.0                 ## Frames per second.
const PATIENCE := 2.0
const FAST := 57.0
const CALM := 12.0                 ## Seconds of running smoothly before the light comes back. Doubles each time.
const FIXED: Array[float] = [0.0, 0.5, 0.72, 1.0]  ## For each detail setting after Auto.

enum Light { PLAIN, FINE, FINEST }

## Fine has soft, detailed shadows and sun rays. The finest also has shade in every corner, which
## costs the most and is missed the least. The High setting adds light bouncing off things.
var light := Light.FINEST

var _slow_time := 0.0
var _limit := 1.0
var _fast_time := 0.0
var _calm := CALM


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	refresh()


func _process(delta: float) -> void:
	if Engine.get_process_frames() > 300:
		adapt(Engine.get_frames_per_second(), delta)


func adapt(frames_per_second: float, delta: float) -> void:
	_slow_time = _slow_time + delta if frames_per_second < SLOW else 0.0
	_fast_time = _fast_time + delta if frames_per_second > FAST else 0.0
	if Settings.detail != Settings.Detail.AUTO:
		return
	if _slow_time > PATIENCE and _limit > LOWEST:
		_slow_time = 0.0
		if light > Light.PLAIN:
			light = (light - 1) as Light
			_shine()
		else:
			_limit = maxf(LOWEST, minf(_limit, get_viewport().scaling_3d_scale) - STEP)
			_fit()
	elif _fast_time > _calm and light < Light.FINEST:
		_fast_time = 0.0
		_calm *= 2.0
		light = (light + 1) as Light
		_shine()


## The detail setting changed.
func refresh() -> void:
	_limit = 1.0
	_slow_time = 0.0
	_fast_time = 0.0
	_calm = CALM
	light = Light.PLAIN if Settings.detail == Settings.Detail.LOW else Light.FINEST
	_shine()
	_fit()


func _shine() -> void:
	var sun: DirectionalLight3D = $"../Sun"
	var air: Environment = ($"../Environment" as WorldEnvironment).environment
	RenderingServer.directional_shadow_atlas_set_size(4096 if light > Light.PLAIN else 2048, true)
	sun.light_angular_distance = 0.45 if light > Light.PLAIN else 0.0
	air.ssao_enabled = light == Light.FINEST
	air.ssil_enabled = Settings.detail == Settings.Detail.HIGH
	($"../Weather" as Weather).rays_allowed = light > Light.PLAIN


func _fit() -> void:
	if Settings.detail != Settings.Detail.AUTO:
		get_viewport().scaling_3d_scale = FIXED[Settings.detail]
		return
	var height := float(get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(GOOD_HEIGHT / maxf(height, 1.0), LOWEST, _limit)
