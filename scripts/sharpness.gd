class_name Sharpness
extends Node
## Keeps the game smooth on any screen. It starts at a detail level that suits the window's
## size, and lowers it a step whenever the game can't keep up.

const GOOD_HEIGHT := 1000.0        ## Rows of pixels worth drawing in full.
const LOWEST := 0.5
const STEP := 0.08
const SLOW := 50.0                 ## Frames per second.
const PATIENCE := 2.0
const FIXED: Array[float] = [0.0, 0.5, 0.72, 1.0]  ## For each detail setting after Auto.

var _slow_time := 0.0
var _limit := 1.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	_slow_time = _slow_time + delta if Engine.get_frames_per_second() < SLOW and Engine.get_process_frames() > 300 else 0.0
	if Settings.detail == Settings.Detail.AUTO and _slow_time > PATIENCE and _limit > LOWEST:
		_slow_time = 0.0
		_limit = maxf(LOWEST, minf(_limit, get_viewport().scaling_3d_scale) - STEP)
		_fit()


## The detail setting changed.
func refresh() -> void:
	_limit = 1.0
	_slow_time = 0.0
	_fit()


func _fit() -> void:
	if Settings.detail != Settings.Detail.AUTO:
		get_viewport().scaling_3d_scale = FIXED[Settings.detail]
		return
	var height := float(get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(GOOD_HEIGHT / maxf(height, 1.0), LOWEST, _limit)
