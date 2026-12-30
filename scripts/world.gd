class_name World
extends Node3D
## Turns a WorldPlan into ground you can walk on: terrain, water, trees, collision and
## the navigation mesh. Also answers questions about the ground, like its height.

const HOME_GROUND := Vector3(0, 0, 6)  ## Open ground in every village.
const LAYER := 1
## Trees and rocks stop you, your aim and your view. People and raiders only walk around
## them, because a unit pushed against a trunk could get stuck there for good.
const PROP_LAYER := 32
const OPEN_STEP := 2.0
const CHUNK := 32                  ## Grid squares per side of one terrain mesh.
const NAV_CELL := 0.5
const TREE_RADIUS := 0.45
const ROAD_SPEED := 1.2
const HUT_SIZE := Vector3(2.5, 2.4, 2.5)
const WADE_DEPTH := 0.9            ## Water deeper than this stops you.

## How fast people and raiders move on each biome's ground.
const GROUND_SPEED: Array[float] = [1.0, 0.9, 0.85, 0.65]

const GROUND_COLORS: Array[Color] = [
	Color(0.47, 0.54, 0.27), Color(0.31, 0.38, 0.20), Color(0.50, 0.50, 0.37), Color(0.33, 0.35, 0.21),
]
const ROAD := Color(0.55, 0.45, 0.33)
## How much of each biome's ground is forest floor, and how much is bare earth. The rest is grass.
const GROUND_KINDS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.95, 0.05), Vector2(0.15, 0.35), Vector2(0.45, 0.40)]
const ROAD_KIND := Vector2(0.0, 1.0)

## Set before loading the scene to choose the land. Otherwise it's a random one.
static var next_plan: WorldPlan

var plan: WorldPlan
var _scenery := Scenery.new()
var _soil := PackedByteArray()
var _height_map: ImageTexture

@onready var _region: NavigationRegion3D = $NavigationRegion


func _ready() -> void:
	plan = next_plan if next_plan else WorldPlan.generate(randi() % 100000)
	next_plan = null
	var sky: Sky = $"../Environment".environment.sky
	sky.sky_material.set_shader_parameter("noise", Textures.noise())
	_build_ground()
	_build_water()
	_block_trees_and_rocks()
	_scenery.build(self)
	add_child(_scenery)
	for b in plan.blocks:
		_add_block(b)


# --- Asking about the ground ---

## Routes and walkable points only work once this is true, a few frames in.
func is_mapped() -> bool:
	return NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0


func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, plan.height_at(point.x, point.z), point.z)


## Closest place to `point` that people can actually stand.
func walkable_point(point: Vector3) -> Vector3:
	return on_ground(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, on_ground(point)))


## The same for somewhere near a place people can already stand. Looking at all the ground
## there is takes most of a millisecond, so this only does it when something is in the way.
func walkable_near(from: Vector3, point: Vector3) -> Vector3:
	return on_ground(point) if _has_room(point) and is_open(from, point) else walkable_point(point)


func _has_room(point: Vector3) -> bool:
	var body := SphereShape3D.new()
	body.radius = 0.55
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = on_ground(point) + Vector3.UP * 0.8
	query.collision_mask = PROP_LAYER | Station.SOLID_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Whether you can walk straight from one place to another: no water, walls, trees or steep
## ground in between. Looking up a route scans the whole island, so this is far cheaper.
func is_open(from: Vector3, to: Vector3) -> bool:
	var length := Vector2(to.x - from.x, to.z - from.z).length()
	if length < 0.2:
		return true
	var steps := ceili(length / OPEN_STEP)
	var dry := plan.sea_level + WorldPlan.SHORE * 0.75
	var last := plan.height_at(from.x, from.z)
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		var height := plan.height_at(at.x, at.z)
		if height < dry or absf(height - last) > length / steps * WorldPlan.MAX_SLOPE:
			return false
		last = height
	var query := PhysicsRayQueryParameters3D.create(on_ground(from) + Vector3.UP * 0.8, on_ground(to) + Vector3.UP * 0.8, PROP_LAYER | Station.SOLID_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func biome_at(point: Vector3) -> WorldPlan.Biome:
	return plan.biome_at(point.x, point.z)


func speed_at(point: Vector3) -> float:
	return ROAD_SPEED if plan.road_at(point.x, point.z) else GROUND_SPEED[biome_at(point)]


func too_deep(point: Vector3) -> bool:
	return plan.sea_level - plan.height_at(point.x, point.z) > WADE_DEPTH


## Lets a shader look up the ground's height. It has to include heights.gdshaderinc.
func show_heights(material: ShaderMaterial) -> void:
	if not _height_map:
		_height_map = ImageTexture.create_from_image(
			Image.create_from_data(plan.side, plan.side, false, Image.FORMAT_RF, plan.heights.to_byte_array()))
	material.set_shader_parameter("heights", _height_map)
	material.set_shader_parameter("origin", plan.origin)
	material.set_shader_parameter("cell", WorldPlan.CELL)
	material.set_shader_parameter("sea", plan.sea_level)


## The same for the map, which blends between the grid points.
func height_picture() -> ImageTexture:
	var picture := Image.create_from_data(plan.side, plan.side, false, Image.FORMAT_RF, plan.heights.to_byte_array())
	picture.convert(Image.FORMAT_RH)
	return ImageTexture.create_from_image(picture)


## The color of the soil at each grid point, and roads in the alpha.
func soil_picture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(plan.side, plan.side, false, Image.FORMAT_RGBA8, _soil))


# --- Building it ---

func _build_ground() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ground.gdshader")
	material.set_shader_parameter("noise", Textures.noise())
	material.set_shader_parameter("bumps", Textures.bumps())
	for picture: String in ["meadow", "forest", "earth", "sand", "rock"]:
		var slot: String = {"sand": "beach_sand", "rock": "cliff_rock"}.get(picture, picture)
		material.set_shader_parameter(slot, load("res://textures/%s.webp" % picture))
	material.set_shader_parameter("sea", plan.sea_level)
	_soil.resize(plan.heights.size() * 4)
	var squares := plan.side - 1
	for cz in range(0, squares, CHUNK):
		for cx in range(0, squares, CHUNK):
			var wide := mini(CHUNK, squares - cx)
			var deep := mini(CHUNK, squares - cz)
			var corners := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			var kinds := PackedVector2Array()
			for iz in range(cz, cz + deep + 1):
				for ix in range(cx, cx + wide + 1):
					var i := iz * plan.side + ix
					corners.append(plan.point(i))
					normals.append(_normal_at(ix, iz))
					var color := ground_color(i)
					_soil[i * 4] = color.r8
					_soil[i * 4 + 1] = color.g8
					_soil[i * 4 + 2] = color.b8
					_soil[i * 4 + 3] = 255 if plan.roads[i] else 0
					color = color.srgb_to_linear()
					color.a = 0.0 if plan.biomes[i] == WorldPlan.Biome.MARSH else 1.0  # How sandy its shore is.
					colors.append(color)
					kinds.append(ROAD_KIND if plan.roads[i] else GROUND_KINDS[plan.biomes[i]])
			var order := PackedInt32Array()
			var faces := PackedVector3Array()
			for iz in deep:
				for ix in wide:
					var i := iz * (wide + 1) + ix
					for corner: int in [i, i + 1, i + wide + 1, i + 1, i + wide + 2, i + wide + 1]:
						order.append(corner)
						faces.append(corners[corner])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = corners
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV] = kinds
			arrays[Mesh.ARRAY_INDEX] = order
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material)
			var instance := MeshInstance3D.new()
			instance.mesh = mesh
			add_child(instance)

			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			_add_collider(shape, Vector3.ZERO)


func _normal_at(ix: int, iz: int) -> Vector3:
	var last := plan.side - 1
	var west := plan.heights[iz * plan.side + maxi(ix - 1, 0)]
	var east := plan.heights[iz * plan.side + mini(ix + 1, last)]
	var north := plan.heights[maxi(iz - 1, 0) * plan.side + ix]
	var south := plan.heights[mini(iz + 1, last) * plan.side + ix]
	return Vector3(west - east, 2.0 * WorldPlan.CELL, north - south).normalized()


## What color the soil is at one grid point. Neighbors blend into each other.
func ground_color(i: int) -> Color:
	if plan.roads[i]:
		return ROAD
	var total := GROUND_COLORS[plan.biomes[i]] * 2.0
	var weight := 2.0
	for step: int in [-1, 1, -plan.side, plan.side]:
		if i + step >= 0 and i + step < plan.biomes.size():
			total += GROUND_COLORS[plan.biomes[i + step]]
			weight += 1.0
	return total / weight


func _build_water() -> void:
	if plan.sea_level < -500.0:
		return
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(4400, 4400)  # Home can be well off the middle.
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/water.gdshader")
	material.set_shader_parameter("waves", Textures.waves())
	material.set_shader_parameter("noise", Textures.noise())
	show_heights(material)
	mesh.material = material
	var water := MeshInstance3D.new()
	water.mesh = mesh
	water.position.y = plan.sea_level
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _block_trees_and_rocks() -> void:
	var trunk := CylinderShape3D.new()
	trunk.radius = TREE_RADIUS
	trunk.height = 5.0
	for at in plan.trees:
		_add_collider(trunk, at + Vector3.UP * 2.0, PROP_LAYER)
	var boulder := SphereShape3D.new()
	boulder.radius = 0.9
	for at in plan.rocks:
		_add_collider(boulder, at + Vector3.UP * 0.2, PROP_LAYER)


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
	# Heights may be a little off, since people stay on the real ground anyway. That halves
	# the size of the map, and with it the time to find a way.
	nav.detail_sample_distance = 12.0
	nav.detail_sample_max_error = 2.0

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
		for at in station.blockers():
			_cut_out(source, at, Stronghold.TENT_SIZE)
		var parts: Array[AABB] = station.solids() if station is Building else station.walls() if station is Stronghold else ([] as Array[AABB])
		if parts:
			for part in parts:
				_cut_out(source, part.position + Vector3(part.size.x, 0, part.size.z) / 2.0, part.size)
	for at in plan.huts:
		_cut_out(source, at, HUT_SIZE)
	_clear_grass(stations)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	_drop_islands(nav)
	_region.navigation_mesh = nav


## Some clifftops are flat enough to walk on, but nothing leads up or down. Whoever ended up
## there could never leave, so only ground that connects to your home counts as walkable.
func _drop_islands(nav: NavigationMesh) -> void:
	var corners := nav.get_vertices()
	var polygons: Array[PackedInt32Array] = []
	var sides: Dictionary[int, PackedInt32Array] = {}  # Which polygons share each edge.
	var start := 0
	var closest := INF
	for p in nav.get_polygon_count():
		var polygon := nav.get_polygon(p)
		polygons.append(polygon)
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			var side := mini(a, b) * corners.size() + maxi(a, b)
			if sides.has(side):
				sides[side].append(p)
			else:
				sides[side] = PackedInt32Array([p])
		var distance := corners[polygon[0]].distance_squared_to(HOME_GROUND)
		if distance < closest:
			closest = distance
			start = p
	var kept := PackedByteArray()
	kept.resize(polygons.size())
	kept[start] = 1
	var open := PackedInt32Array([start])
	while not open.is_empty():
		var p := open[-1]
		open.remove_at(open.size() - 1)
		var polygon := polygons[p]
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			for next in sides[mini(a, b) * corners.size() + maxi(a, b)]:
				if not kept[next]:
					kept[next] = 1
					open.append(next)
	nav.clear_polygons()
	for p in polygons.size():
		if kept[p]:
			nav.add_polygon(polygons[p])


func _clear_grass(stations: Array[Station]) -> void:
	var places: Array[Rect2] = []
	for station in stations:
		places.append(_area(station.global_position, station.size, 0.7))
		for at in station.blockers():
			places.append(_area(at, Stronghold.TENT_SIZE, 0.2))
		if station is Stronghold:
			for wall: AABB in station.walls():
				places.append(_area(wall.get_center(), wall.size, 0.3))
	for at in plan.huts:
		places.append(_area(at, HUT_SIZE, 0.2))
	_scenery.clear_ground(places)


func _area(at: Vector3, size: Vector3, margin: float) -> Rect2:
	return Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z).grow(margin)


func _cut_out(source: NavigationMeshSourceGeometryData3D, at: Vector3, size: Vector3) -> void:
	var x := size.x / 2.0
	var z := size.z / 2.0
	source.add_projected_obstruction(PackedVector3Array([
		at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z), at + Vector3(-x, 0, z),
	]), at.y - 1.5, size.y + 3.0, false)
