class_name Flyers
extends Node3D
## Birds circling over the land by day, and a balloon that drifts around the island.

const FLOCKS := [
	{count = 16, radius = 90.0, height = 46.0, speed = 8.0, loose = 16.0, vee = false, color = Color(0.92, 0.93, 0.95)},
	{count = 13, radius = 210.0, height = 74.0, speed = 13.0, loose = 1.2, vee = true, color = Color(0.17, 0.17, 0.20)},
	{count = 10, radius = 60.0, height = 58.0, speed = -7.0, loose = 12.0, vee = false, color = Color(0.13, 0.12, 0.14)},
]
const BALLOON_RADIUS := 175.0
const BALLOON_SPEED := 2.4
const GORES := 16
const STRIPES: Array[Color] = [Color(0.86, 0.22, 0.18), Color(0.97, 0.86, 0.62), Color(0.95, 0.62, 0.18), Color(0.97, 0.86, 0.62)]

var balloon := Node3D.new()
var _flocks: Array[MultiMeshInstance3D] = []
var _envelope: StandardMaterial3D
var _burner := OmniLight3D.new()
var _time := randf() * 400.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # Birds don't stop in the air when you pause.
	for entry in FLOCKS:
		_flocks.append(_add_flock(entry))
	_add_balloon()


func _process(delta: float) -> void:
	_time += delta
	var out := smoothstep(0.75, 0.35, Weather.dark) > 0.5
	for i in _flocks.size():
		var entry: Dictionary = FLOCKS[i]
		_flocks[i].visible = out and Weather.mist < 0.6
		var angle: float = i * 2.1 + _time * entry.speed / entry.radius
		_flocks[i].position = Vector3(cos(angle) * entry.radius, entry.height + 6.0 * sin(_time * 0.11 + i), sin(angle) * entry.radius) \
				+ Vector3(40.0 * sin(_time * 0.013 + i), 0, 40.0 * cos(_time * 0.017 + i))
		_flocks[i].rotation.y = -angle + (PI if entry.speed > 0.0 else 0.0)
	var way := _time * BALLOON_SPEED / BALLOON_RADIUS
	balloon.position = Vector3(sin(way) * BALLOON_RADIUS, 88.0 + 5.0 * sin(_time * 0.09), cos(way) * BALLOON_RADIUS)
	balloon.rotation = Vector3(0.02 * sin(_time * 0.5), _time * 0.02, 0.02 * cos(_time * 0.43))
	# The burner roars now and then, and lights the whole thing up from inside.
	var burn := smoothstep(0.35, 0.75, sin(_time * 0.7)) * (0.85 + 0.15 * sin(_time * 23.0))
	_envelope.emission_energy_multiplier = Weather.dark * (0.10 + 0.75 * burn)
	_burner.light_energy = Weather.dark * (0.3 + 4.0 * burn)


func _add_flock(entry: Dictionary) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _bird_mesh(entry.color)
	many.instance_count = entry.count
	for i: int in entry.count:
		var at := Vector3(randf_range(-1, 1) * entry.loose, randf_range(-0.4, 0.4) * entry.loose, randf_range(-1, 1) * entry.loose)
		if entry.vee:
			@warning_ignore("integer_division")
			var row := (i + 1) / 2
			at = Vector3(row * 2.3 * (1.0 if i % 2 else -1.0), randf() * 0.5, row * 2.1)
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		many.set_instance_custom_data(i, Color(randf(), randf(), 0.35 if entry.vee else 2.0, randf()))
	var flock := MultiMeshInstance3D.new()
	flock.multimesh = many
	flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flock)
	return flock


## Flies toward -Z. The UV says how far along the wing a corner is.
func _bird_mesh(color: Color) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corner := func(at: Vector3, along: float) -> void:
		surface.set_uv(Vector2(along, 0))
		surface.set_normal(Vector3.UP)
		surface.add_vertex(at)
	for side: float in [-1.0, 1.0]:
		var root_front := Vector3(side * 0.06, 0, -0.14)
		var root_back := Vector3(side * 0.06, 0, 0.16)
		var bend_front := Vector3(side * 0.42, 0, -0.20)
		var bend_back := Vector3(side * 0.40, 0, 0.06)
		var tip := Vector3(side * 0.95, 0, 0.08)
		for part: Array in [[root_front, 0.0], [bend_front, 0.7], [root_back, 0.0], [root_back, 0.0], [bend_front, 0.7], [bend_back, 0.7],
				[bend_front, 0.7], [tip, 1.0], [bend_back, 0.7]]:
			corner.call(part[0], part[1])
	for part: Vector3 in [Vector3(0, 0, -0.42), Vector3(0.07, 0, 0), Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), Vector3(0.12, 0, 0.42), Vector3(-0.07, 0, 0),
			Vector3(-0.07, 0, 0), Vector3(0.12, 0, 0.42), Vector3(-0.12, 0, 0.42)]:
		corner.call(part, 0.0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/bird.gdshader")
	paint.set_shader_parameter("color", color)
	surface.set_material(paint)
	return surface.commit()


func _add_balloon() -> void:
	add_child(balloon)
	_envelope = StandardMaterial3D.new()
	_envelope.vertex_color_use_as_albedo = true
	_envelope.vertex_color_is_srgb = true
	_envelope.roughness = 0.8
	_envelope.emission_enabled = true
	_envelope.emission = Color(1.0, 0.55, 0.24)
	_envelope.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	for i in GORES:
		surface.set_color(STRIPES[i % STRIPES.size()])
		for r in rings:
			var a := _envelope_point(i, r, rings)
			var b := _envelope_point(i + 1, r, rings)
			var c := _envelope_point(i, r + 1, rings)
			var d := _envelope_point(i + 1, r + 1, rings)
			for at: Vector3 in [a, b, c, b, d, c]:
				surface.set_normal(Vector3(at.x, (at.y - 9.0) * 0.8, at.z).normalized())
				surface.add_vertex(at)
	surface.set_material(_envelope)
	var skin := MeshInstance3D.new()
	skin.mesh = surface.commit()
	balloon.add_child(skin)
	var wicker := Color(0.45, 0.31, 0.18)
	Shapes.box(balloon, Vector3(2.2, 1.3, 2.2), Vector3(0, -3.0, 0), wicker)
	Shapes.box(balloon, Vector3(2.4, 0.18, 2.4), Vector3(0, -2.35, 0), wicker.darkened(0.3))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var rope := Shapes.cylinder(balloon, 0.03, 0.03, 3.6, Vector3(x * 1.2, -0.7, z * 1.2), Color(0.25, 0.2, 0.15))
			rope.rotation = Vector3(z * -0.07, 0, x * 0.07)
	_burner.position.y = 1.5
	_burner.omni_range = 16.0
	_burner.light_color = Color(1.0, 0.6, 0.3)
	balloon.add_child(_burner)


func _envelope_point(gore: int, ring: int, rings: int) -> Vector3:
	var t := float(ring) / rings
	var angle := TAU * gore / GORES
	var down := PI * (1.0 - t)
	var wide := 8.0 * sin(down * 0.93 + 0.07 * PI) if t > 0.3 else lerpf(1.6, 8.0 * sin(PI * 0.7 * 0.93 + 0.07 * PI), t / 0.3)
	return Vector3(sin(angle) * wide, 1.0 + 17.0 * smoothstep(-0.12, 1.08, t), cos(angle) * wide)
