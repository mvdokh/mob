class_name Shapes
## Helpers for building props in code.


const BRASS := Color(0.62, 0.47, 0.20)


static func material(color: Color, glow := false, grain := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.set_meta("color", color)
	m.roughness = 1.0
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif grain:
		_add_grain(m)
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Wood, steel or stone, going by the color. The pictures are projected from three sides, so
## no shape needs its own layout.
static func _add_grain(m: StandardMaterial3D) -> void:
	var color := m.albedo_color
	if color.is_equal_approx(BRASS):
		m.albedo_color = Color(0.92, 0.62, 0.20)
		m.metallic = 0.55
		m.roughness = 0.38
		return
	if color.s < 0.16 and color.b >= color.r and color.v > 0.5:
		m.metallic = 0.75
		m.roughness = 0.36
		return
	if color.v > 0.76 and color.s < 0.5:
		return  # Skin and linen are smooth.
	var is_wood := color.s >= 0.16 and (color.h < 0.17 or color.h > 0.97)
	_cover(m, "wood" if is_wood else "grain", 1.0 if is_wood else 0.9)


static func _cover(m: StandardMaterial3D, picture: String, scale: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.albedo_color = Color(m.albedo_color.r * 1.16, m.albedo_color.g * 1.16, m.albedo_color.b * 1.16, m.albedo_color.a)
	m.albedo_texture = load("res://textures/%s.webp" % picture)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/%s_bumps.webp" % picture)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Walls laid from blocks of stone.
static func masonry(color: Color) -> StandardMaterial3D:
	var m := material(color, false, false)
	_cover(m, "masonry", 0.42)
	m.set_meta("keep", true)
	return m


## Cloth only has small bumps.
static func add_weave(m: StandardMaterial3D) -> void:
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.5
	m.normal_enabled = Textures.bumps() != null
	m.normal_texture = Textures.bumps()
	m.normal_scale = 0.45


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, at, material(color))


static func cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return add(parent, mesh, at, material(color, glow))


## Flames on a few cards that always face you, with sparks rising out of them.
static func fire(parent: Node3D, colors: Array[Color]) -> void:
	for i in 3:
		var card := QuadMesh.new()
		card.size = Vector2(1.9 - i * 0.35, 3.0 - i * 0.7)
		card.center_offset = Vector3(0, card.size.y / 2.0, 0)
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://shaders/flame.gdshader")
		flame.set_shader_parameter("noise", Textures.noise())
		flame.set_shader_parameter("outer", colors[0])
		flame.set_shader_parameter("inner", colors[1])
		flame.set_shader_parameter("seed", i * 0.37 + randf())
		flame.render_priority = i
		var instance := add(parent, card, Vector3((i - 1) * 0.22, -0.12, (i % 2) * 0.2), flame)
		instance.custom_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 3.5, 3))
	var sparks := CPUParticles3D.new()
	sparks.amount = 14
	sparks.lifetime = 1.7
	sparks.position.y = 0.6
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.45
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.5, 0.8, 0.3)
	sparks.initial_velocity_min = 1.2
	sparks.initial_velocity_max = 2.8
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var spark := QuadMesh.new()
	spark.size = Vector2(0.05, 0.05)
	var glow := material(colors[0].lerp(colors[1], 0.35), true)
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark.material = glow
	sparks.mesh = spark
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sparks)


## A window or doorway that's dark by day and lit from inside at night.
static func window(parent: Node3D, size: Vector3, at: Vector3, glow := 1.6) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/window.gdshader")
	paint.set_shader_parameter("glow", glow)
	return add(parent, mesh, at, paint)


## Cloth you can make out from far away, even at night.
static func banner(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var cloth := box(parent, size, at, color)
	var paint: StandardMaterial3D = cloth.mesh.material
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.22
	return cloth


## A field of grain, in rows along x.
static func crops(parent: Node3D, field: Vector3, rows: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ripe := Color(0.80, 0.66, 0.30)
	var stalk := Color(0.42, 0.50, 0.20)
	for i in 9:
		var angle := TAU * i / 9.0 + (i % 2) * 0.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := out.cross(Vector3.UP) * 0.022
		var foot := out * 0.04
		var top := out * (0.13 + 0.03 * (i % 3)) + Vector3.UP * (0.62 - 0.05 * (i % 3))
		var ear := top + out * 0.05 + Vector3.UP * 0.13
		surface.set_normal((Vector3.UP + out * 0.6).normalized())
		for corner: Array in [
			[stalk, foot - side * 0.5], [stalk, foot + side * 0.5], [ripe, top],
			[ripe, top - side * 1.3], [ripe, top + side * 1.3], [ripe, ear],
			[ripe, top + side * 1.3], [ripe, top - side * 1.3], [ripe, top - (ear - top) * 0.4],
		]:
			surface.set_color(corner[0])
			surface.add_vertex(corner[1])
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 1.0
	surface.set_material(paint)
	var plants := roundi((field.x - 0.6) / 0.24)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = surface.commit()
	many.instance_count = plants * rows
	for i in many.instance_count:
		@warning_ignore("integer_division")
		var row := i / plants
		var at := Vector3((i % plants + 0.5) * 0.24 - plants * 0.12, 0.12, (row - (rows - 1) / 2.0) * field.z / rows)
		at += Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.07, 0.07))
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.1)), at))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	parent.add_child(instance)


## An invisible box for collision or for pointing at.
static func body(parent: Node3D, size: Vector3, layer: int) -> StaticBody3D:
	var result := StaticBody3D.new()
	result.collision_layer = layer
	result.collision_mask = 0
	result.position.y = size.y / 2.0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	result.add_child(shape)
	parent.add_child(result)
	return result


## A small number that floats up and fades, like "+1".
static func popup(parent: Node3D, text: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.007
	label.position = at
	parent.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y + 1.0, 0.9)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)


static func add(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, mat: Material) -> MeshInstance3D:
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


## Joins all plain shapes under `parent` into one mesh per color, so a detailed building
## costs no more to draw than a few boxes. Anything that glows or moves stays separate.
static func merge(parent: Node3D) -> void:
	var groups := {}  # A color, or a whole material for special ones.
	var done: Array[MeshInstance3D] = []
	for part: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh as PrimitiveMesh
		var paint := mesh.material as StandardMaterial3D if mesh else null
		if not paint or paint.emission_enabled or paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or part.get_child_count() > 0:
			continue
		var key: Variant = paint if paint.has_meta("keep") else paint.get_meta("color", paint.albedo_color)
		if not groups.has(key):
			groups[key] = SurfaceTool.new()
			groups[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key].append_from(mesh, 0, _place_in(part, parent))
		done.append(part)
	for part in done:
		part.get_parent().remove_child(part)
		part.free()
	for key: Variant in groups:
		var joined := MeshInstance3D.new()
		groups[key].set_material(key if key is Material else material(key))
		joined.mesh = groups[key].commit()
		parent.add_child(joined)


static func _place_in(node: Node3D, root: Node3D) -> Transform3D:
	var place := Transform3D.IDENTITY
	while node != root:
		place = node.transform * place
		node = node.get_parent_node_3d()
	return place
