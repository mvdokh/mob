class_name Shots
## What you see of a shot: a flash, a streak, a puff of dust where it lands, and arrows.


static func flash(parent: Node3D, at: Vector3, strength: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.76, 0.42)
	light.light_energy = 5.0 * strength
	light.omni_range = 9.0
	parent.add_child(light)
	light.global_position = at
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.09)
	fade.tween_callback(light.queue_free)
	var burst := _card(parent, at, 0.34 * strength, Color(1.0, 0.82, 0.45), true)
	burst.tween_property(burst.get_meta("card"), "scale", Vector3.ONE * 0.2, 0.06)
	burst.tween_callback(burst.get_meta("card").queue_free)
	_puff(parent, at, 0.35, Color(0.78, 0.77, 0.75, 0.42))


static func tracer(parent: Node3D, from: Vector3, to: Vector3, dust: bool) -> void:
	if DisplayServer.get_name() == "headless" or from.distance_to(to) < 1.0:
		return
	var streak := Shapes.box(parent, Vector3(0.018, 0.018, minf(7.0, from.distance_to(to) * 0.5)), Vector3.ZERO, Color.WHITE)
	streak.mesh.material = Shapes.material(Color(1.0, 0.88, 0.60), true)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_send(streak, from, to, 260.0)
	if dust:
		_puff(parent, to, 0.30, Color(0.60, 0.54, 0.45, 0.6))


static func arrow(parent: Node3D, from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.5:
		return
	_send(Shapes.box(parent, Vector3(0.03, 0.03, 0.8), Vector3.ZERO, Color(0.35, 0.27, 0.18)), from, to, 55.0)


static func _send(thing: MeshInstance3D, from: Vector3, to: Vector3, speed: float) -> void:
	thing.global_position = from
	var way := (to - from).normalized()
	thing.look_at(to, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var flight := thing.create_tween()
	flight.tween_property(thing, "global_position", to, from.distance_to(to) / speed)
	flight.tween_callback(thing.queue_free)


static func _puff(parent: Node3D, at: Vector3, size: float, color: Color) -> void:
	var tween := _card(parent, at, size, color, false)
	var card: MeshInstance3D = tween.get_meta("card")
	tween.tween_property(card, "scale", Vector3.ONE * 3.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(card.mesh.material, "albedo_color:a", 0.0, 0.5)
	tween.parallel().tween_property(card, "position:y", card.position.y + 0.35, 0.5)
	tween.tween_callback(card.queue_free)


static func _card(parent: Node3D, at: Vector3, size: float, color: Color, glow: bool) -> Tween:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.albedo_color = color
	paint.albedo_texture = Textures.puff()
	quad.material = paint
	var card := MeshInstance3D.new()
	card.mesh = quad
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(card)
	card.global_position = at
	card.rotation.z = randf() * TAU
	var tween := card.create_tween()
	tween.set_meta("card", card)
	return tween
