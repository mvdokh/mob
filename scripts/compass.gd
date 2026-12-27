class_name Compass
extends Control
## A strip showing what lies in the direction you're looking: home, fires you've found,
## the red camp, and where a raid is gathering. The one nearest the middle shows its distance.

const SPAN := deg_to_rad(150)      ## How much of the horizon the strip covers.
const HOME_COLOR := Color(1.0, 0.55, 0.2)
const RAID_COLOR := Color(1.0, 0.3, 0.25)

@export var camera: Camera3D
@export var site: Site
@export var raids: Raids


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.08, 0.09, 0.55))
	var font := get_theme_default_font()

	var marks: Array[Dictionary] = [{"at": site.beacon.global_position, "color": HOME_COLOR, "lit": true}]
	for o in site.outposts:
		if o.known:
			marks.append({"at": o.global_position, "color": Outpost.RED if o.red else Outpost.BANNERS[o.biome], "lit": o.is_burning()})
	marks.append({"at": site.stronghold.global_position, "color": Outpost.RED, "lit": true, "big": true})
	if raids.phase == Raids.Phase.GATHERING:
		for camp in raids.camps:
			marks.append({"at": camp, "color": RAID_COLOR, "lit": true, "smoke": true})

	var nearest: Dictionary = {}
	for mark in marks:
		mark.offset = _offset(mark.at - camera.global_position)
		if absf(mark.offset) > 0.5:
			continue
		var x: float = size.x * (0.5 + mark.offset)
		if mark.has("smoke"):
			Icons.cross(self, Vector2(x, 15), mark.color)
			continue
		var r := 11.0 if mark.has("big") else 7.0
		var shape := PackedVector2Array([Vector2(x, 15 - r), Vector2(x + r, 15), Vector2(x, 15 + r), Vector2(x - r, 15)])
		if mark.lit:
			draw_colored_polygon(shape, mark.color)
		else:
			shape.append(shape[0])
			draw_polyline(shape, mark.color, 2.0, true)
		if absf(mark.offset) < 0.06 and (nearest.is_empty() or absf(mark.offset) < absf(nearest.offset)):
			nearest = mark
	if nearest:
		var distance := Vector2(nearest.at.x - camera.global_position.x, nearest.at.z - camera.global_position.z).length()
		var text := str(roundi(distance))
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		Icons.number(self, Vector2((size.x - width) / 2.0, size.y + 18), text, Color.WHITE, 15)


## Where a direction falls on the strip: 0 is straight ahead, and the ends are at 0.5.
func _offset(direction: Vector3) -> float:
	var forward := -camera.global_basis.z
	return Vector2(forward.x, forward.z).angle_to(Vector2(direction.x, direction.z)) / SPAN
