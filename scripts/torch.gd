class_name Torch
extends Node3D
## A burning stick that throws real light. Posts light themselves at dusk. The ones people
## carry are raised by whoever holds them.

const COLOR := Color(1.0, 0.62, 0.30)
const FAR := 40.0                  ## Its light fades out at this distance. The flame doesn't.
const MOST_LIGHTS := 10            ## Only this many throw light at once: the ones nearest you.

static var _paints: Array[ShaderMaterial] = []
static var _halo: ShaderMaterial
static var _sticks := {}           ## Shared shapes, so a crowd of torches stays cheap to draw.

## A post decides for itself when to burn.
var is_post := false
var lit := false:
	set(value):
		lit = value
		if not is_post:
			visible = value

var _fire := Node3D.new()
var _light := OmniLight3D.new()
var _level := 0.0
var _share := 0.0                  ## How much light it may throw right now.
var _is_near := false
var _brightness := 1.0
var _time := randf() * 20.0
var _dusk := randf_range(0.25, 0.6)  ## They don't all come on at the same moment.


## A torch on a post, standing at a place on the ground.
static func post(parent: Node3D, at: Vector3, height := 1.9) -> Torch:
	var torch := Torch.new()
	torch.is_post = true
	torch.position = at
	torch._add_stick(0.045, 0.055, height, height / 2.0, Color(0.30, 0.22, 0.15))
	torch._add_stick(0.10, 0.05, 0.16, height + 0.02, Color(0.16, 0.13, 0.12))
	torch._add_fire(height + 0.08, 9.0, 1.7, true)
	parent.add_child(torch)
	return torch


## A torch for a hand. `reach` is how far it lights the ground, in meters.
static func held(parent: Node3D, reach: float, brightness: float, halo := true) -> Torch:
	var torch := Torch.new()
	torch._add_stick(0.026, 0.018, 0.52, 0.12, Color(0.34, 0.25, 0.17))
	torch._add_fire(0.36, reach, brightness, halo)
	torch.lit = false
	parent.add_child(torch)
	return torch


func _add_fire(height: float, reach: float, brightness: float, halo: bool) -> void:
	_brightness = brightness
	_fire.position.y = height
	add_child(_fire)
	if _paints.is_empty():
		_prepare()
	var card := QuadMesh.new()
	card.size = Vector2(0.34, 0.62)
	card.center_offset = Vector3(0, 0.27, 0)
	card.material = _paints.pick_random()
	_add_card(card, Vector3.ZERO)
	if halo:
		var glow := QuadMesh.new()
		glow.size = Vector2(2.8, 2.8)
		glow.material = _halo
		_add_card(glow, Vector3(0, 0.2, 0))
	_light.position.y = 0.35
	_light.light_color = COLOR
	_light.omni_range = reach
	_light.omni_attenuation = 1.15
	_light.light_specular = 0.4
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = FAR - 10.0
	_light.distance_fade_length = 10.0
	_fire.add_child(_light)
	_fire.visible = false


func _add_stick(top: float, bottom: float, length: float, middle: float, color: Color) -> void:
	var key := [top, bottom, length]
	if not _sticks.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = length
		mesh.radial_segments = 8
		mesh.rings = 1
		mesh.material = Shapes.material(color)
		_sticks[key] = mesh
	var stick := MeshInstance3D.new()
	stick.mesh = _sticks[key]
	stick.position.y = middle
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stick)


func _add_card(mesh: Mesh, at: Vector3) -> void:
	var card := MeshInstance3D.new()
	card.mesh = mesh
	card.position = at
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	_fire.add_child(card)


static func _prepare() -> void:
	for i in 4:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/flame.gdshader")
		paint.set_shader_parameter("noise", Textures.noise())
		paint.set_shader_parameter("outer", Beacon.FLAMES[0])
		paint.set_shader_parameter("inner", Beacon.FLAMES[1])
		paint.set_shader_parameter("seed", i * 0.27)
		_paints.append(paint)
	_halo = ShaderMaterial.new()
	_halo.shader = preload("res://shaders/halo.gdshader")


func _ready() -> void:
	add_to_group(&"torches")


## Gives the light to the burning torches nearest to a point. Called a few times a second.
static func share_light(tree: SceneTree, eye: Vector3) -> void:
	var burning: Array[Torch] = []
	var distance := {}
	for torch: Torch in tree.get_nodes_in_group(&"torches"):
		torch._is_near = false
		if torch._level > 0.0 and torch.is_visible_in_tree():
			burning.append(torch)
			distance[torch] = torch.global_position.distance_squared_to(eye)
	burning.sort_custom(func(a: Torch, b: Torch) -> bool: return distance[a] < distance[b])
	for torch in burning.slice(0, MOST_LIGHTS):
		torch._is_near = distance[torch] < FAR * FAR


func _process(delta: float) -> void:
	if is_post:
		lit = Weather.dark > _dusk
	_level = move_toward(_level, 1.0 if lit else 0.0, delta * 1.6)
	_fire.visible = _level > 0.0
	if not _fire.visible or not is_visible_in_tree():
		return
	_time += delta
	_fire.scale = Vector3.ONE * _level
	_share = move_toward(_share, 1.0 if _is_near else 0.0, delta * 2.0)
	_light.visible = _share > 0.0
	_light.light_energy = _brightness * _level * _share * (1.0 + 0.10 * sin(_time * 12.7) + 0.07 * sin(_time * 19.3))
