class_name Shapes
## Helpers for building low-poly placeholder props in code.


static func material(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, material(color))


static func cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return _add(parent, mesh, at, material(color, glow))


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


static func _add(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, mat: Material) -> MeshInstance3D:
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance
