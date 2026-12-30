class_name Shots
## What you see of a shot: a flash, a streak, a puff of dust where it lands, arrows, and explosions.

static var _cloud: QuadMesh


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
	puff(parent, at, 0.35, Color(0.78, 0.77, 0.75, 0.42))


static func tracer(parent: Node3D, from: Vector3, to: Vector3, dust: bool) -> void:
	if DisplayServer.get_name() == "headless" or from.distance_to(to) < 1.0:
		return
	var streak := Shapes.box(parent, Vector3(0.018, 0.018, minf(7.0, from.distance_to(to) * 0.5)), Vector3.ZERO, Color.WHITE)
	streak.mesh.material = Shapes.material(Color(1.0, 0.88, 0.60), true)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_send(streak, from, to, 260.0)
	if dust:
		puff(parent, to, 0.30, Color(0.60, 0.54, 0.45, 0.6))


static func arrow(parent: Node3D, from: Vector3, to: Vector3, speed := 55.0) -> void:
	if from.distance_to(to) < 0.5:
		return
	_send(Shapes.box(parent, Vector3(0.03, 0.03, 0.8), Vector3.ZERO, Color(0.35, 0.27, 0.18)), from, to, speed)


static func _send(thing: MeshInstance3D, from: Vector3, to: Vector3, speed: float) -> void:
	thing.global_position = from
	var way := (to - from).normalized()
	thing.look_at(to, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var flight := thing.create_tween()
	flight.tween_property(thing, "global_position", to, from.distance_to(to) / speed)
	flight.tween_callback(thing.queue_free)


## A stone lobbed at you, which lands after `seconds`.
static func stone(parent: Node3D, from: Vector3, to: Vector3, seconds: float) -> void:
	var rock := Shapes.box(parent, Vector3(0.13, 0.11, 0.12), Vector3.ZERO, Color(0.42, 0.40, 0.38))
	rock.global_position = from
	var middle := (from + to) / 2.0 + Vector3.UP * from.distance_to(to) * 0.12
	var flight := rock.create_tween()
	flight.tween_method(func(t: float) -> void:
		rock.global_position = from.lerp(middle, t).lerp(middle.lerp(to, t), t)
		rock.rotation = Vector3(7.0, 5.0, 0.0) * t, 0.0, 1.0, seconds)
	flight.tween_callback(rock.queue_free)


## A bomb going off: a flash, a ball of fire, smoke, a ring along the ground, and bits flying.
static func blast(parent: Node3D, at: Vector3, radius: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.32)
	light.light_energy = 11.0
	light.omni_range = radius * 3.4
	parent.add_child(light)
	light.global_position = at + Vector3.UP
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	fade.tween_callback(light.queue_free)
	for i in 7:  # The fireball,
		var out := Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1)) * radius * 0.34
		_billow(parent, at, out, radius * randf_range(0.75, 1.0), randf_range(0.8, 1.15), randf_range(0.9, 1.3))
	for i in 5:  # smoke rolling out along the ground,
		var angle := TAU * (i + randf()) / 5.0
		_billow(parent, at, Vector3(sin(angle), 0.12, cos(angle)) * radius * 0.75, radius * randf_range(0.5, 0.7), 0.35, randf_range(1.1, 1.6))
	for i in 4:  # and a column of it.
		_billow(parent, at, Vector3(randf_range(-0.3, 0.3), 0.7 + i * 0.35, randf_range(-0.3, 0.3)) * radius, radius * randf_range(0.6, 0.85), 0.45, randf_range(1.7, 2.4))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.90
	hoop.outer_radius = 1.0
	hoop.rings = 40
	hoop.ring_segments = 5
	var paint := Shapes.material(Color(1.0, 0.90, 0.72, 0.55), true)
	var ring := Shapes.add(parent, hoop, Vector3.ZERO, paint)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.global_position = at + Vector3.UP * 0.25
	var spread := ring.create_tween().set_parallel()
	spread.tween_property(ring, "scale", Vector3(radius, 0.4, radius), 0.30).from(Vector3.ONE * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	spread.tween_property(paint, "albedo_color:a", 0.0, 0.30)
	spread.chain().tween_callback(ring.queue_free)
	var bits := CPUParticles3D.new()
	bits.amount = 26
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.lifetime = 1.3
	bits.direction = Vector3.UP
	bits.spread = 62.0
	bits.initial_velocity_min = 5.0
	bits.initial_velocity_max = 13.0
	bits.gravity = Vector3.DOWN * 18.0
	bits.angular_velocity_max = 500.0
	bits.particle_flag_rotate_y = true
	bits.scale_amount_min = 0.4
	bits.scale_amount_max = 1.4
	var bit := BoxMesh.new()
	bit.size = Vector3(0.11, 0.08, 0.14)
	bit.material = Shapes.material(Color(0.25, 0.20, 0.15), false, false)
	bits.mesh = bit
	parent.add_child(bits)
	bits.global_position = at + Vector3.UP * 0.2
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


## One cloud of fire and smoke that swells while it rolls outward.
static func _billow(parent: Node3D, at: Vector3, out: Vector3, size: float, heat: float, seconds: float) -> void:
	if not _cloud:
		_cloud = QuadMesh.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/blast.gdshader")
		paint.set_shader_parameter("noise", Textures.noise())
		_cloud.material = paint
	var card := MeshInstance3D.new()
	card.mesh = _cloud
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.extra_cull_margin = size
	card.set_instance_shader_parameter("heat", heat)
	card.set_instance_shader_parameter("luck", randf())
	parent.add_child(card)
	card.global_position = at + out * 0.2
	card.scale = Vector3.ONE * size * 0.5
	var tween := card.create_tween().set_parallel()
	tween.tween_property(card, "scale", Vector3.ONE * size * 1.5, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(card, "global_position", at + out, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tween.tween_method(func(age: float) -> void: card.set_instance_shader_parameter("age", age), 0.0, 1.0, seconds)
	tween.chain().tween_callback(card.queue_free)


static func puff(parent: Node3D, at: Vector3, size: float, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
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
