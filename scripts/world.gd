class_name World
extends Node3D
## Turns a WorldPlan into ground you can walk on: terrain, water, trees, collision and
## the navigation mesh. Also answers questions about the ground, like its height.

const LAYER := 1
## Trees and rocks stop you, your aim and your view. People and raiders only walk around
## them, because a unit pushed against a trunk could get stuck there for good.
const PROP_LAYER := 32
const CHUNK := 32                  ## Grid squares per side of one terrain mesh.
const NAV_CELL := 0.5
const TREE_RADIUS := 0.45
const ROAD_SPEED := 1.2
const WADE_DEPTH := 0.9            ## Water deeper than this stops you.

## How fast people and raiders move on each biome's ground.
const GROUND_SPEED: Array[float] = [1.0, 0.9, 0.85, 0.65]

const GROUND_COLORS: Array[Color] = [
	Color(0.58, 0.64, 0.38), Color(0.36, 0.47, 0.30), Color(0.58, 0.56, 0.52), Color(0.38, 0.42, 0.31),
]
const SAND := Color(0.78, 0.72, 0.56)
const CLIFF := Color(0.42, 0.40, 0.39)
const ROAD := Color(0.64, 0.55, 0.42)

## Set before loading the scene to choose the land. Otherwise it's a random one.
static var next_plan: WorldPlan

var plan: WorldPlan

@onready var _region: NavigationRegion3D = $NavigationRegion


func _ready() -> void:
	plan = next_plan if next_plan else WorldPlan.generate(randi() % 100000)
	next_plan = null
	_build_ground()
	_build_water()
	_build_trees()
	_build_rocks()
	for b in plan.blocks:
		_add_block(b)


# --- Asking about the ground ---

func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, plan.height_at(point.x, point.z), point.z)


## Closest place to `point` that people can actually stand.
func walkable_point(point: Vector3) -> Vector3:
	return on_ground(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, on_ground(point)))


func biome_at(point: Vector3) -> WorldPlan.Biome:
	return plan.biome_at(point.x, point.z)


func speed_at(point: Vector3) -> float:
	return ROAD_SPEED if plan.road_at(point.x, point.z) else GROUND_SPEED[biome_at(point)]


func too_deep(point: Vector3) -> bool:
	return plan.sea_level - plan.height_at(point.x, point.z) > WADE_DEPTH


# --- Building it ---

func _build_ground() -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	var squares := plan.side - 1
	for cz in range(0, squares, CHUNK):
		for cx in range(0, squares, CHUNK):
			var corners := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			for iz in range(cz, mini(cz + CHUNK, squares)):
				for ix in range(cx, mini(cx + CHUNK, squares)):
					var i := iz * plan.side + ix
					_add_triangle(corners, normals, colors, i, i + 1, i + plan.side)
					_add_triangle(corners, normals, colors, i + 1, i + plan.side + 1, i + plan.side)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = corners
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material)
			var instance := MeshInstance3D.new()
			instance.mesh = mesh
			add_child(instance)

			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(corners)
			_add_collider(shape, Vector3.ZERO)


## One flat-shaded triangle. Its color says what the ground is.
func _add_triangle(corners: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, a: int, b: int, c: int) -> void:
	var pa := plan.point(a)
	var pb := plan.point(b)
	var pc := plan.point(c)
	var normal := (pc - pa).cross(pb - pa).normalized()
	var color: Color
	var low := minf(pa.y, minf(pb.y, pc.y))
	if normal.y < 0.82:
		color = CLIFF
	elif low < plan.sea_level + 0.9:
		color = SAND if plan.biomes[a] != WorldPlan.Biome.MARSH else GROUND_COLORS[WorldPlan.Biome.MARSH].darkened(0.15)
	elif plan.roads[a] + plan.roads[b] + plan.roads[c] >= 2:
		color = ROAD
	else:
		color = (GROUND_COLORS[plan.biomes[a]] + GROUND_COLORS[plan.biomes[b]] + GROUND_COLORS[plan.biomes[c]]) / 3.0
	# A little variation keeps big areas from looking like plastic.
	color = color.lightened(0.05 * (hash(a * 2 + (1 if b > c else 0)) % 100) / 100.0)
	for p: Vector3 in [pa, pb, pc]:
		corners.append(p)
		normals.append(normal)
		colors.append(color)


func _build_water() -> void:
	if plan.sea_level < -500.0:
		return
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2400, 2400)
	var material := Shapes.material(Color(0.25, 0.42, 0.50, 0.86))
	material.roughness = 0.35
	mesh.material = material
	var water := MeshInstance3D.new()
	water.mesh = mesh
	water.position.y = plan.sea_level
	add_child(water)


func _build_trees() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.24
	trunk.height = 2.0
	trunk.radial_segments = 5
	trunk.rings = 1
	trunk.material = Shapes.material(Color(0.34, 0.26, 0.19))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.9
	crown.height = 5.2
	crown.radial_segments = 7
	crown.rings = 1
	crown.material = Shapes.material(Color(0.24, 0.38, 0.24))
	var shape := CylinderShape3D.new()
	shape.radius = TREE_RADIUS
	shape.height = 5.0
	_plant(plan.trees, trunk, 0.9, 1.0)
	_plant(plan.trees, crown, 4.0, 1.0)
	for at in plan.trees:
		_add_collider(shape, at + Vector3.UP * 2.0, PROP_LAYER)


func _build_rocks() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.9
	mesh.height = 1.5
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = Shapes.material(Color(0.47, 0.46, 0.45))
	var shape := SphereShape3D.new()
	shape.radius = 0.9
	_plant(plan.rocks, mesh, 0.3, 1.6)
	for at in plan.rocks:
		_add_collider(shape, at + Vector3.UP * 0.2, PROP_LAYER)


## Draws one mesh at many places, split into areas so hidden ones cost nothing.
func _plant(places: PackedVector3Array, mesh: Mesh, lift: float, stretch: float) -> void:
	var area := CHUNK * WorldPlan.CELL / 2.0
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


func _add_block(b: Array) -> void:
	var size := Vector3(b[2], b[3], b[4])
	var center := Vector3(b[0], b[3] / 2.0, b[1])
	Shapes.box(self, size, center, Color(0.36, 0.36, 0.37))
	var shape := BoxShape3D.new()
	shape.size = size
	_add_collider(shape, center)


func _add_collider(shape: Shape3D, at: Vector3, layer := LAYER) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	add_child(body)


## Called by the site once its stations exist, so people path around them.
func build_navigation(stations: Array[Station]) -> void:
	var nav := NavigationMesh.new()
	nav.cell_size = NAV_CELL
	nav.cell_height = 0.25
	nav.agent_radius = 0.5
	nav.agent_height = 1.75
	# A little more forgiving than WorldPlan.MAX_SLOPE, so every planned route exists here.
	nav.agent_max_climb = 1.0
	nav.agent_max_slope = 42.0
	nav.region_min_size = 6.0

	var source := NavigationMeshSourceGeometryData3D.new()
	var faces := PackedVector3Array()
	var dry := plan.sea_level + WorldPlan.SHORE * 0.75
	for iz in plan.side - 1:
		for ix in plan.side - 1:
			var i := iz * plan.side + ix
			for corners: Array in [[i, i + 1, i + plan.side], [i + 1, i + plan.side + 1, i + plan.side]]:
				if plan.heights[corners[0]] > dry and plan.heights[corners[1]] > dry and plan.heights[corners[2]] > dry:
					for c: int in corners:
						faces.append(plan.point(c))
	source.add_faces(faces, Transform3D.IDENTITY)

	for b in plan.blocks:
		_cut_out(source, Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]))
	for at in plan.trees:
		_cut_out(source, at, Vector3(TREE_RADIUS * 2, 3, TREE_RADIUS * 2))
	for at in plan.rocks:
		_cut_out(source, at, Vector3(1.6, 2, 1.6))
	for station in stations:
		if station.solid:
			_cut_out(source, station.global_position, station.size)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	_region.navigation_mesh = nav


func _cut_out(source: NavigationMeshSourceGeometryData3D, at: Vector3, size: Vector3) -> void:
	var x := size.x / 2.0
	var z := size.z / 2.0
	source.add_projected_obstruction(PackedVector3Array([
		at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z), at + Vector3(-x, 0, z),
	]), at.y - 1.5, size.y + 3.0, false)
