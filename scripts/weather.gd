class_name Weather
extends Node3D
## The time of day and the weather. They only change how the land looks and sounds: nobody
## walks, sees or fights any differently because of them.
## To start at another hour or in other weather: `-- --time=21 --weather=fog`

enum Kind { CLEAR, CLOUDY, RAIN, FOG }

const MORNING := 10.0              ## The hour a new game starts.
const DAY_HOUR := 20.0             ## How many seconds an hour takes by day,
const TWILIGHT_HOUR := 30.0        ## around sunrise and sunset,
const NIGHT_HOUR := 12.0           ## and at night.
const SUN_HEIGHT := 50.0           ## In degrees, at noon.
const MOON_HEIGHT := 42.0
const CHANGE_TIME := 14.0          ## Seconds for the weather to turn.
const SOAK_TIME := 18.0            ## Seconds of rain until puddles are full,
const DRY_TIME := 70.0             ## and until they're gone again.
const CLOUDS: Array[float] = [0.0, 0.7, 1.0, 0.45]  ## By kind of weather.
const MOONLIGHT := Color(0.56, 0.68, 1.0)
const AURORA_CHANCE := 0.6          ## Per night. The first one always has it.
const STORM := 0.75                ## Lightning comes when it rains at least this hard.
const FLASH_TIME := 0.55
const DROPS := 2600
const SPLASHES := 420

## The sky by the height of the sun, in degrees. "away" is the horizon on the far side of
## the sun, and "level" is how bright anything is that makes its own color.
const SKIES := [
	{at = -13.0, zenith = Color(0.045, 0.075, 0.17), horizon = Color(0.13, 0.19, 0.32), away = Color(0.12, 0.17, 0.30),
		light = Color(1.0, 0.45, 0.20), energy = 0.0, cloud = Color(0.22, 0.27, 0.40), shade = Color(0.09, 0.12, 0.21), level = Color(0.09, 0.12, 0.20)},
	{at = -5.0, zenith = Color(0.09, 0.14, 0.32), horizon = Color(0.74, 0.38, 0.30), away = Color(0.22, 0.25, 0.42),
		light = Color(1.0, 0.45, 0.20), energy = 0.0, cloud = Color(0.80, 0.40, 0.40), shade = Color(0.20, 0.19, 0.32), level = Color(0.26, 0.24, 0.32)},
	{at = 2.0, zenith = Color(0.15, 0.25, 0.55), horizon = Color(1.0, 0.55, 0.22), away = Color(0.47, 0.45, 0.66),
		light = Color(1.0, 0.48, 0.18), energy = 2.3, cloud = Color(1.0, 0.60, 0.38), shade = Color(0.42, 0.33, 0.50), level = Color(0.62, 0.50, 0.48)},
	{at = 11.0, zenith = Color(0.13, 0.31, 0.66), horizon = Color(0.98, 0.78, 0.55), away = Color(0.58, 0.68, 0.84),
		light = Color(1.0, 0.72, 0.42), energy = 2.7, cloud = Color(1.0, 0.91, 0.80), shade = Color(0.58, 0.59, 0.69), level = Color(0.92, 0.85, 0.78)},
	{at = 26.0, zenith = Color(0.10, 0.32, 0.72), horizon = Color(0.60, 0.76, 0.90), away = Color(0.60, 0.76, 0.90),
		light = Color(1.0, 0.91, 0.76), energy = 2.35, cloud = Color(1.0, 0.98, 0.95), shade = Color(0.60, 0.67, 0.76), level = Color(1.0, 1.0, 1.0)},
]

## For anything that looks different in the dark, like torches. From 0 to 1.
static var dark := 0.0
static var mist := 0.0

@export var sun: DirectionalLight3D
@export var environment: WorldEnvironment
@export var world: World

var hour := MORNING
var kind := Kind.CLEAR
var clouds := 0.0
var rain := 0.0
var wetness := 0.0

var _spell_left := 0.0
var _coming: Array = []            ## What's already decided: kinds of weather and how long they last.
var _luck := RandomNumberGenerator.new()  ## Its own dice, so the weather never changes a raid.
var _drops: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _sky: ShaderMaterial
var _rays := SunRays.new()

var rays_allowed := true:
	set(value):
		rays_allowed = value
		_rays.allowed = value
var _torch_clock := 0.0
var _spark := RandomNumberGenerator.new()  ## For the sky's own surprises.
var _aurora := 1.0
var _had_night := false
var _bolt_clock := 14.0
var _flash := 0.0
var _thunder_in := -1.0
var _thunder_volume := 0.0


func _ready() -> void:
	_luck.seed = world.plan.land_seed
	_spark.seed = world.plan.land_seed + 1
	_sky = environment.environment.sky.sky_material
	# The first day: a shower or some clouds, then a clear sunset. After that, anything goes.
	_coming = [
		[Kind.CLEAR, _luck.randf_range(35.0, 55.0)],
		[Kind.RAIN if _luck.randf() < 0.7 else Kind.CLOUDY, _luck.randf_range(50.0, 65.0)],
		[Kind.CLEAR, _luck.randf_range(120.0, 140.0)],
	]
	_drops = _add_rain(preload("res://shaders/rain.gdshader"), Vector2(0.014, 0.75), DROPS)
	_splashes = _add_rain(preload("res://shaders/splash.gdshader"), Vector2(0.10, 0.07), SPLASHES)
	world.show_heights(_splashes.multimesh.mesh.material)
	add_child(Flyers.new())
	if not _rays.is_inside_tree():
		add_child(_rays)
	_next_spell()
	_read_arguments()
	_apply()


func _read_arguments() -> void:
	var start := hour
	var wanted := kind
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="):
			start = fposmod(arg.trim_prefix("--time=").to_float(), 24.0)
		elif arg.begins_with("--weather="):
			wanted = maxi(0, Kind.keys().find(arg.trim_prefix("--weather=").to_upper())) as Kind
	if start != hour or wanted != kind:
		jump(start, wanted)


## Go straight to an hour and a kind of weather.
func jump(to: float, now: Kind) -> void:
	hour = to
	kind = now
	_spell_left = 80.0
	clouds = CLOUDS[kind]
	rain = 1.0 if kind == Kind.RAIN else 0.0
	mist = 1.0 if kind == Kind.FOG else 0.0
	wetness = rain
	_apply()


const REMEMBERED: Array[StringName] = [&"hour", &"kind", &"clouds", &"rain", &"mist", &"wetness", &"_spell_left", &"_coming", &"_aurora", &"_had_night"]


## For saved games.
func remember() -> Dictionary:
	var data := {luck = _luck.state, spark = _spark.state}
	for what in REMEMBERED:
		data[what] = mist if what == &"mist" else get(what)
	return data


func recall(data: Dictionary) -> void:
	_luck.state = data.luck
	_spark.state = data.spark
	mist = data.mist
	for what in REMEMBERED:
		if what != &"mist":
			set(what, data[what])
	_apply()


func _process(delta: float) -> void:
	hour = fposmod(hour + delta / _hour_length(), 24.0)
	_spell_left -= delta
	if _spell_left <= 0.0:
		_next_spell()
	var step := delta / CHANGE_TIME
	clouds = move_toward(clouds, CLOUDS[kind], step)
	rain = move_toward(rain, 1.0 if kind == Kind.RAIN and clouds > 0.8 else 0.0, step)
	mist = move_toward(mist, 1.0 if kind == Kind.FOG else 0.0, step * 0.7)
	_torch_clock -= delta
	var camera := get_viewport().get_camera_3d()
	if _torch_clock <= 0.0 and dark > 0.0 and camera:
		_torch_clock = 0.3
		Torch.share_light(get_tree(), camera.global_position)
	_storm(delta)
	if dark > 0.9:
		_had_night = true
	elif dark <= 0.0 and _had_night:  # Decide during the day, so it never pops in or out.
		_had_night = false
		_aurora = _spark.randf_range(0.6, 1.0) if _spark.randf() < AURORA_CHANCE else 0.0
	wetness = move_toward(wetness, 1.0, delta / SOAK_TIME * rain) if rain > 0.1 else move_toward(wetness, 0.0, delta / DRY_TIME)
	_apply()


## Lightning now and then, and thunder a little later.
func _storm(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta / FLASH_TIME)
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			Sounds.play("thunder", Vector3.INF, _thunder_volume)
	if rain < STORM:
		return
	_bolt_clock -= delta
	if _bolt_clock <= 0.0:
		_bolt_clock = _spark.randf_range(9.0, 22.0)
		var angle := _spark.randf() * TAU
		_sky.set_shader_parameter("bolt", Vector3(sin(angle), _spark.randf(), cos(angle)))
		_flash = 1.0
		_thunder_in = _spark.randf_range(0.5, 3.2)
		_thunder_volume = -2.0 - 3.0 * _thunder_in


func _hour_length() -> float:
	if hour < 5.0 or hour > 19.5:
		return NIGHT_HOUR
	return TWILIGHT_HOUR if hour < 7.0 or hour > 17.0 else DAY_HOUR


func _next_spell() -> void:
	if _coming.is_empty():
		var is_misty := hour > 2.0 and hour < 8.0
		var chances := PackedFloat32Array([0.55, 0.25, 0.25, 0.16 if is_misty else 0.03])
		chances[kind] = 0.0
		_coming.append([_luck.rand_weighted(chances), _luck.randf_range(50.0, 90.0)])
	var spell: Array = _coming.pop_front()
	kind = spell[0]
	_spell_left = spell[1]


## How high the sun or moon stands in degrees. Below zero it has set.
static func _height(at: float, top: float) -> float:
	return top * sin((at - 6.0) / 12.0 * PI)


static func _direction(at: float, top: float) -> Vector3:
	var up := deg_to_rad(_height(at, top))
	var around := deg_to_rad(35.0 - (at - 10.0) * 11.0)
	return Vector3(sin(around) * cos(up), sin(up), cos(around) * cos(up))


# --- Making it look that way ---

func _apply() -> void:
	var height := _height(hour, SUN_HEIGHT)
	dark = smoothstep(4.0, -7.0, height)
	var night := smoothstep(-5.0, -13.0, height)
	var look := _look_at(height)
	var gray := clouds * 0.75
	var zenith := _dull(look.zenith, look.away, gray)
	var horizon := _dull(look.horizon, look.away, gray)
	var away := _dull(look.away, look.away, gray)
	var level: Color = (look.level as Color).srgb_to_linear() * (1.0 - 0.35 * clouds)

	var to_sun := _direction(hour, SUN_HEIGHT)
	var to_moon := _direction(fposmod(hour + 12.0, 24.0), MOON_HEIGHT)
	var hidden := (1.0 - 0.82 * clouds) * (1.0 - 0.6 * mist)
	if height > -5.0:
		sun.basis = Basis.looking_at(-to_sun)
		sun.light_color = look.light
		sun.light_energy = look.energy * hidden
	else:  # One lamp does for both, since they're never up together.
		sun.basis = Basis.looking_at(-to_moon)
		sun.light_color = MOONLIGHT
		sun.light_energy = 0.62 * night * (1.0 - 0.6 * clouds) * (1.0 - 0.4 * mist)

	var air := environment.environment
	air.ambient_light_color = Color(0.36, 0.46, 0.74)
	air.ambient_light_sky_contribution = lerpf(1.0, 0.45, night)
	air.ambient_light_energy = lerpf(0.92, 0.80, night) + (0.30 + 0.30 * night) * clouds
	var shimmer := _aurora * night * (1.0 - clouds) * (1.0 - mist) * (0.85 + 0.15 * sin(hour * 9.0))
	air.ambient_light_color = air.ambient_light_color.lerp(Color(0.30, 0.68, 0.58), 0.45 * shimmer)
	air.ambient_light_energy += 0.7 * _flash * _flash
	air.glow_intensity = lerpf(0.5, 0.9, dark)
	var haze := away.lerp(horizon, 0.35)
	air.fog_light_color = haze
	air.fog_density = 0.0011 + 0.0022 * rain + 0.0060 * mist
	air.fog_sun_scatter = 0.28 * hidden * (1.0 - dark)
	# Low sun makes the longest beams. A little haze makes them stronger, a lot hides them.
	var low := 1.0 - smoothstep(8.0, 40.0, height)
	if height > -5.0:
		_rays.shine(to_sun, look.light, (0.34 + 0.52 * low) * smoothstep(-4.0, 1.0, height) * (1.0 - 0.9 * clouds) * (1.0 - 0.5 * mist))
	else:
		_rays.shine(to_moon, MOONLIGHT, 0.16 * night * (1.0 - 0.9 * clouds))

	_sky.set_shader_parameter("zenith", zenith)
	_sky.set_shader_parameter("horizon", horizon)
	_sky.set_shader_parameter("away", away)
	_sky.set_shader_parameter("haze", haze)
	_sky.set_shader_parameter("cloud_light", _dull(look.cloud, look.away, gray))
	_sky.set_shader_parameter("cloud_dark", _dull(look.shade, look.away, gray * 0.7) * Color(1, 1, 1) * (1.0 - 0.25 * rain))
	_sky.set_shader_parameter("sun_color", (look.light as Color) * clampf((height + 4.0) / 6.0, 0.0, 1.0))
	_sky.set_shader_parameter("to_sun", to_sun)
	_sky.set_shader_parameter("to_moon", to_moon)
	_sky.set_shader_parameter("night", night)
	_sky.set_shader_parameter("overcast", clouds)
	_sky.set_shader_parameter("mistiness", mist)
	_sky.set_shader_parameter("aurora", shimmer)
	_sky.set_shader_parameter("flash", _flash * lerpf(0.8, 0.5, dark))
	# The sun comes out while the air is still full of rain.
	_sky.set_shader_parameter("rainbow", 0.8 * smoothstep(0.15, 0.7, wetness) * (1.0 - clouds * 0.7) * (1.0 - rain) * smoothstep(1.0, 5.0, height) * (1.0 - mist))

	RenderingServer.global_shader_parameter_set(&"daylight", Vector3(level.r, level.g, level.b))
	RenderingServer.global_shader_parameter_set(&"dark", dark)
	RenderingServer.global_shader_parameter_set(&"wetness", wetness)
	RenderingServer.global_shader_parameter_set(&"rainfall", rain)
	RenderingServer.global_shader_parameter_set(&"mist", mist)
	RenderingServer.global_shader_parameter_set(&"cloud_shadow", 0.40 * hidden * (1.0 - dark))
	RenderingServer.global_shader_parameter_set(&"windy", 1.0 + 0.9 * rain + 0.3 * clouds - 0.6 * mist)
	_drops.visible = rain > 0.01
	_splashes.visible = rain > 0.01


## Blends the two nearest rows of SKIES.
func _look_at(height: float) -> Dictionary:
	var i := 0
	while i < SKIES.size() - 2 and height > SKIES[i + 1].at:
		i += 1
	var low: Dictionary = SKIES[i]
	var high: Dictionary = SKIES[i + 1]
	var t := clampf(inverse_lerp(low.at, high.at, height), 0.0, 1.0)
	var look := {}
	for key: String in low:
		look[key] = lerp(low[key], high[key], t)
	return look


## Clouds turn every color toward the same gray.
static func _dull(color: Color, sky: Color, amount: float) -> Color:
	var gray := sky.get_luminance() * 0.82
	return color.lerp(Color(gray * 0.96, gray, gray * 1.05), amount)


func _add_rain(shader: Shader, size: Vector2, count: int) -> MultiMeshInstance3D:
	var card := QuadMesh.new()
	card.size = size
	var paint := ShaderMaterial.new()
	paint.shader = shader
	card.material = paint
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = card
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)  # It follows you, so it's always in view.
	add_child(instance)
	return instance
