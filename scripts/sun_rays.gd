class_name SunRays
extends MeshInstance3D
## Draws beams of sunlight over the whole picture. Weather sets how strong they are.

var allowed := true:
	set(value):
		allowed = value
		visible = allowed and _strength > 0.01

var paint := ShaderMaterial.new()

var _strength := 0.0


func _init() -> void:
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	paint.shader = preload("res://shaders/rays.gdshader")
	paint.render_priority = 100
	card.material = paint
	mesh = card
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)  # It covers the screen, wherever you are.


func shine(to_light: Vector3, color: Color, strength: float) -> void:
	_strength = strength
	visible = allowed and strength > 0.01
	paint.set_shader_parameter("to_light", to_light)
	paint.set_shader_parameter("color", color)
	paint.set_shader_parameter("strength", strength)
