class_name Scenery
extends Node3D
## What the land looks like up close: grass around you, trees and rocks. World decides
## where trees and rocks stand and what blocks the way. This only draws them.

const GRASS_STEP := 0.5            ## Meters between tufts.
const GRASS_BLOCK := 14            ## Tufts per side of one block, so blocks behind you aren't drawn.
const GRASS_BLOCKS := 8
const BLADES := 17
const CLEAR_SIDE := 1024           ## Pixels per side of the map of places without grass.
const GRASS: Array[float] = [1.0, 0.7, 0.45, 0.9]  ## How much grows, by biome.
const CONIFERS: Array[float] = [0.2, 0.75, 0.95, 0.3]  ## The share of firs, by biome.

var _world: World
var _grass := Node3D.new()
var _grass_material := ShaderMaterial.new()
var _cleared := Image.create(CLEAR_SIDE, CLEAR_SIDE, false, Image.FORMAT_R8)


func build(world: World) -> void:
	_world = world
	_plant_trees()
	_plant_rocks()
	_plant_grass()


## Keeps the grass around you.
func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_grass.global_position = Vector3(snappedf(camera.global_position.x, GRASS_STEP), 0, snappedf(camera.global_position.z, GRASS_STEP))


# --- Grass ---

func _plant_grass() -> void:
	var plan := _world.plan
	var colors := Image.create(plan.side, plan.side, false, Image.FORMAT_RGBA8)
	for i in plan.heights.size():
		var color := _world.ground_color(i)
		color.a = 0.0 if plan.roads[i] else GRASS[plan.biomes[i]]
		colors.set_pixel(i % plan.side, i / plan.side, color)
	_grass_material.shader = preload("res://shaders/grass.gdshader")
	_world.show_heights(_grass_material)
	_grass_material.set_shader_parameter("colors", ImageTexture.create_from_image(colors))
	_grass_material.set_shader_parameter("noise", Textures.noise())
	_grass_material.set_shader_parameter("reach", GRASS_STEP * GRASS_BLOCK * GRASS_BLOCKS / 2.0)
	add_child(_grass)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _tuft()
	many.instance_count = GRASS_BLOCK * GRASS_BLOCK
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(i % GRASS_BLOCK, 0, i / GRASS_BLOCK) * GRASS_STEP))
	var width := GRASS_BLOCK * GRASS_STEP
	for z in GRASS_BLOCKS:
		for x in GRASS_BLOCKS:
			var block := MultiMeshInstance3D.new()
			block.multimesh = many
			block.material_override = _grass_material
			block.position = Vector3(x - GRASS_BLOCKS / 2.0, 0, z - GRASS_BLOCKS / 2.0) * width
			block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			block.custom_aabb = AABB(Vector3(-1, -60, -1), Vector3(width + 2, 160, width + 2))
			_grass.add_child(block)


## No grass grows under buildings and where people work.
func clear_ground(places: Array[Rect2]) -> void:
	var plan := _world.plan
	var span := plan.side * WorldPlan.CELL
	var corner := plan.origin - Vector2.ONE * WorldPlan.CELL * 0.5
	for place in places:
		var from := (place.position - corner) / span * CLEAR_SIDE
		_cleared.fill_rect(Rect2i(Vector2i(from.floor()), Vector2i((place.size / span * CLEAR_SIDE).ceil())), Color.WHITE)
	_grass_material.set_shader_parameter("cleared", ImageTexture.create_from_image(_cleared))


## A few curved blades leaning away from each other.
func _tuft() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in BLADES:
		var angle := TAU * i / BLADES * 2.0 + rng.randf()
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.009, 0.015)
		var root := out * rng.randf_range(0.02, 0.30)
		var height := rng.randf_range(0.10, 0.30)
		var middle := root + out * 0.05 + Vector3.UP * height * 0.55
		var top := root + out * rng.randf_range(0.05, 0.14) + Vector3.UP * height
		for corner: Array in [
			[root - side, 0.0], [root + side, 0.0], [middle - side * 0.8, 0.55],
			[root + side, 0.0], [middle + side * 0.8, 0.55], [middle - side * 0.8, 0.55],
			[middle - side * 0.8, 0.55], [middle + side * 0.8, 0.55], [top, 1.0],
		]:
			surface.set_uv(Vector2(0.5, corner[1]))
			surface.set_normal(Vector3.UP)
			surface.add_vertex(corner[0])
	return surface.commit()


# --- Trees and rocks ---

func _plant_trees() -> void:
	var firs: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var oaks: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for at in _world.plan.trees:
		var luck := absi(hash(at))
		var is_fir := (luck / 7 % 100) / 100.0 < CONIFERS[_world.biome_at(at)]
		(firs if is_fir else oaks)[luck % 2].append(at)
	var bark := Shapes.material(Color(0.30, 0.23, 0.17))
	var needles := _foliage(Textures.needles(), Color(0.17, 0.27, 0.15), 0.05)
	var leaves := _foliage(Textures.leaf(), Color(0.27, 0.36, 0.13), 0.09)
	for i in 2:
		_plant(firs[i], _fir(i, bark, needles), 0.0, 1.0)
		_plant(oaks[i], _oak(i, bark, leaves), 0.0, 1.15)


func _foliage(picture: Texture2D, color: Color, sway: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/leaves.gdshader")
	material.set_shader_parameter("leaf", picture)
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("sway", sway)
	material.set_shader_parameter("noise", Textures.noise())
	return material


## Rings of drooping branches, shorter toward the top. Each branch is folded along its
## middle like a roof, so it looks full from the side as well as from above.
func _fir(kind: int, bark: Material, needles: Material) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21 + kind
	var mesh := _trunk(6.2, 0.21, 0.03, bark)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(needles)
	var rings := 11
	for ring in rings:
		var up := ring / float(rings - 1)
		var reach := lerpf(2.05, 0.42, pow(up, 0.85))
		var count := roundi(lerpf(8.0, 4.0, up))
		for i in count:
			var angle := TAU * (i + rng.randf_range(-0.25, 0.25)) / count + ring * 1.3
			var out := Vector3(cos(angle), 0, sin(angle))
			var long := reach * rng.randf_range(0.82, 1.12)
			var from := Vector3(0, lerpf(1.35, 6.0, up) + rng.randf_range(-0.12, 0.12), 0)
			var to := from + out * long + Vector3.DOWN * long * lerpf(0.42, 0.20, up)
			var side := Vector3(-out.z, 0, out.x) * long * 0.52
			var droop := Vector3.DOWN * long * 0.30
			var shade := lerpf(0.72, 1.12, up)
			for half: float in [-1.0, 1.0]:
				_card(surface, [from, from + side * half + droop, to + side * half * 0.9 + droop, to],
					[Vector2(0.5, 0), Vector2(0.5 + half * 0.5, 0), Vector2(0.5 + half * 0.5, 1), Vector2(0.5, 1)],
					[0.45 * shade, 0.75 * shade, shade, shade], (out * 0.75 + Vector3.UP * 0.65 + side.normalized() * half * 0.45).normalized())
	for i in 3:
		var side := Vector3(cos(i * PI / 3.0), 0, sin(i * PI / 3.0)) * 0.34
		_card(surface, [Vector3(0, 5.6, 0) - side, Vector3(0, 5.6, 0) + side, Vector3(0, 6.9, 0) + side, Vector3(0, 6.9, 0) - side],
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [1.0, 1.0, 1.15, 1.15], Vector3.UP)
	return surface.commit(mesh)


## Several round masses of leaves on a forked trunk.
func _oak(kind: int, bark: Material, leaves: Material) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + kind
	var mesh := _trunk(4.0, 0.26, 0.10, bark)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(leaves)
	var middle := Vector3(0, 4.2, 0)
	var masses: Array[Vector4] = [Vector4(0, 4.9, 0, 1.45)]
	for i in 5:
		var angle := TAU * i / 5.0 + rng.randf_range(-0.4, 0.4)
		masses.append(Vector4(cos(angle) * 1.15, rng.randf_range(3.3, 4.4), sin(angle) * 1.15, rng.randf_range(0.95, 1.3)))
	for mass in masses:
		var center := Vector3(mass.x, mass.y, mass.z)
		for i in 26:
			# The golden angle spreads the cards evenly over a ball.
			var y := 1.0 - 2.0 * (i + 0.5) / 26.0
			var around := i * 2.39996 + mass.w * 9.0
			var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
			var at := center + out * mass.w * rng.randf_range(0.72, 1.0)
			var facing := (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
			var side := facing.cross(Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT).normalized().rotated(facing, rng.randf() * TAU)
			var up := side.cross(facing)
			var size := rng.randf_range(0.48, 0.70)
			var from_middle := (at - middle).length() / 2.4
			var shade := clampf(0.42 + from_middle * 0.45 + (at.y - 3.4) * 0.11, 0.35, 1.15)
			_card(surface, [at - side * size - up * size, at + side * size - up * size, at + side * size + up * size, at - side * size + up * size],
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [shade, shade, shade, shade], ((at - middle).normalized() + out * 0.6 + Vector3.UP * 0.2).normalized())
	return surface.commit(mesh)


func _card(surface: SurfaceTool, corners: Array, uvs: Array, shades: Array, normal: Vector3) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		surface.set_color(Color(clampf(shades[i] * 0.8, 0, 1), 0, 0))
		surface.set_uv(uvs[i])
		surface.set_normal(normal)
		surface.add_vertex(corners[i])


func _trunk(height: float, bottom: float, top: float, bark: Material) -> ArrayMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height + 0.4
	cylinder.radial_segments = 8
	cylinder.rings = 3
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var arrays := cylinder.get_mesh_arrays()
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in corners.size():
		var y := corners[i].y + cylinder.height / 2.0 - 0.4
		var flare := 1.0 + 0.55 * exp(-maxf(0.0, y) * 5.0)
		corners[i] = Vector3(corners[i].x * flare, y, corners[i].z * flare)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, bark)
	return mesh


func _plant_rocks() -> void:
	var kinds: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for at in _world.plan.rocks:
		kinds[absi(hash(at)) % 3].append(at)
	for i in 3:
		_plant(kinds[i], _rock(i), 0.15, 1.5)


## A ball with lumps and flat breaks.
func _rock(kind: int) -> Mesh:
	var ball := SphereMesh.new()
	ball.radius = 0.95
	ball.height = 1.6
	ball.radial_segments = 14
	ball.rings = 8
	var arrays := ball.get_mesh_arrays()
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var lumps := FastNoiseLite.new()
	lumps.seed = kind
	lumps.frequency = 0.9
	var rng := RandomNumberGenerator.new()
	rng.seed = kind + 40
	var breaks: Array[Plane] = []
	for i in 6:
		breaks.append(Plane(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.55, 0.8)))
	for i in corners.size():
		var at := corners[i] * (1.0 + 0.45 * lumps.get_noise_3dv(corners[i]))
		for cut in breaks:
			if cut.distance_to(at) > 0.0:
				at = cut.project(at)
		corners[i] = at
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Shapes.material(Color(0.50, 0.48, 0.45)))
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, order.size(), 3):
		var a := corners[order[i]]
		var b := corners[order[i + 1]]
		var c := corners[order[i + 2]]
		var flat := (c - a).cross(b - a).normalized()
		if flat.is_zero_approx():
			continue
		for at: Vector3 in [a, b, c]:
			surface.set_normal((flat + at.normalized() * 0.6).normalized())
			surface.add_vertex(at)
	return surface.commit()


## Draws one mesh at many places, split into areas so hidden ones cost nothing.
func _plant(places: PackedVector3Array, mesh: Mesh, lift: float, stretch: float) -> void:
	var area := World.CHUNK * WorldPlan.CELL / 2.0
	var groups: Dictionary[Vector2i, Array] = {}
	for at in places:
		var key := Vector2i(floori(at.x / area), floori(at.z / area))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(at)
	for key in groups:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = groups[key].size()
		for i in groups[key].size():
			var at: Vector3 = groups[key][i]
			var random := float(hash(at) % 1000) / 1000.0
			var size := 0.8 + random * 0.5
			var turned := Basis(Vector3.UP, random * TAU).scaled(Vector3(size * lerpf(1.0, stretch, random), size, size))
			many.set_instance_transform(i, Transform3D(turned, at + Vector3.UP * lift * size))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = many
		add_child(instance)
