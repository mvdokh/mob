class_name Smoke
extends Node3D
## A tall column of drifting puffs, visible from anywhere on the map.

const PUFFS := 30
const HEIGHT := 34.0
const RISE_TIME := 9.0

var _time := 0.0
var _strength := 0.0
var _leaving := false


func _ready() -> void:
	var card := QuadMesh.new()
	card.size = Vector2(2.6, 2.6)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/smoke.gdshader")
	material.set_shader_parameter("noise", Textures.noise())
	card.material = material
	for i in PUFFS:
		var puff := MeshInstance3D.new()
		puff.mesh = card
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.set_instance_shader_parameter("luck", randf())
		add_child(puff)
	_process(0.0)


func disperse() -> void:
	_leaving = true


func _process(delta: float) -> void:
	_time += delta
	_strength = move_toward(_strength, 0.0 if _leaving else 1.0, delta / 2.0)
	if _leaving and _strength == 0.0:
		queue_free()
	for i in PUFFS:
		var t := fposmod(_time / RISE_TIME + float(i) / PUFFS, 1.0)
		var puff: MeshInstance3D = get_child(i)
		var wind := t * t * 9.0
		puff.position = Vector3(sin(t * 5.0 + i * 2.4) * (0.6 + t) + wind, t * HEIGHT, cos(t * 4.0 + i * 1.7) * (0.6 + t) + wind * 0.4)
		puff.scale = Vector3.ONE * maxf(0.01, lerpf(0.9, 5.2, pow(t, 0.8)))
		puff.set_instance_shader_parameter("low", 1.0 - t)
		puff.set_instance_shader_parameter("fade", _strength * smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.55, 1.0, t)))
