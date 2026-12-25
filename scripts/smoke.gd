class_name Smoke
extends Node3D
## A tall column of drifting puffs, visible from anywhere on the map.

const PUFFS := 14
const HEIGHT := 34.0
const RISE_TIME := 9.0

var _time := 0.0
var _strength := 0.0
var _leaving := false


func _ready() -> void:
	for i in PUFFS:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 8
		mesh.rings = 4
		var material := Shapes.material(Color(0.16, 0.14, 0.14), true)
		material.disable_fog = true
		mesh.material = material
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		puff.position = Vector3(sin(t * 5.0 + i) * 1.2 + t * 5.0, t * HEIGHT, cos(t * 4.0 + i) * 1.2)
		puff.scale = Vector3.ONE * maxf(0.01, lerpf(0.8, 3.2, t) * _strength * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.85, 1.0, t)))
