class_name Pointer
extends Control
## Draws the guide's advice: a line of text, and a marker over the place it's about. When
## that place is off screen, the marker waits at the edge with an arrow toward it.

const MARGIN := Vector2(70, 230)   ## Clear of the advice above and the people list below.
const AIM_ROOM := 90.0             ## Pointing at it this closely, its name takes the marker's place.

@export var camera: Camera3D
@export var guide: Guide


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not guide.text:
		return
	_draw_line()
	if guide.at != Vector3.INF:
		_draw_marker()


func _draw_line() -> void:
	var font := get_theme_default_font()
	var words := font.get_string_size(guide.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var keys := font.get_string_size(guide.keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var gap := 34.0 if guide.keys else 0.0
	var x := (size.x - words - gap - keys) / 2.0
	Icons.number(self, Vector2(x, 142), guide.text, guide.color, 24)
	if guide.keys:
		var left := x + words + gap - 10.0
		draw_rect(Rect2(left, 120, keys + 20.0, 28), Color(0.08, 0.08, 0.09, 0.7))
		draw_rect(Rect2(left, 120, keys + 20.0, 28), Color(1, 1, 1, 0.5), false, 1.5)
		draw_string(font, Vector2(left + 10.0, 140), guide.keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)


	if guide.hint:
		var wide := font.get_string_size(guide.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		Icons.number(self, Vector2((size.x - wide) / 2.0, 170), guide.hint, Color(1, 1, 1, 0.75), 15)


func _draw_marker() -> void:
	var center := size / 2.0
	var behind := camera.is_position_behind(guide.at)
	var place := camera.unproject_position(guide.at) * (size / get_viewport_rect().size)
	if behind:
		place = center + (center - place).normalized() * size.length()
	var room := center - MARGIN
	var out := place - center
	var over := maxf(absf(out.x) / room.x, absf(out.y) / room.y)
	if over > 1.0 or behind:
		place = center + out / over
		var direction := out.normalized()
		var side := direction.orthogonal()
		var tip := place + direction * 30.0
		draw_colored_polygon(PackedVector2Array([tip, tip - direction * 13.0 + side * 9.0, tip - direction * 13.0 - side * 9.0]), guide.color)
	if guide.fire and guide.fire.highlighted and place.distance_to(center) < AIM_ROOM:
		_draw_health(center + Vector2(0, 52))
		return
	var bounce := 3.0 * sin(Time.get_ticks_msec() / 220.0)
	place.y += bounce
	draw_circle(place, 16.0, Color(0, 0, 0, 0.5), true, -1, true)
	draw_arc(place, 16.0, 0, TAU, 32, guide.color, 2.5, true)
	if guide.fire:
		Icons.flame(self, place, guide.color)
	elif guide.color == Guide.HOT:
		Icons.cross(self, place, guide.color)
	else:
		Icons.house(self, place, guide.color)
	var text := "%d m" % roundi(camera.global_position.distance_to(guide.at))
	var width := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	Icons.number(self, place + Vector2(-width / 2.0, 36), text, Color.WHITE, 15)
	_draw_health(place + Vector2(0, 44))


## How much of a red fire is left, once it's been hit.
func _draw_health(top: Vector2) -> void:
	if guide.fire and guide.fire.red and guide.fire.health < guide.fire.full_health:
		var bar := Rect2(top - Vector2(32, 0), Vector2(64, 7))
		draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * guide.fire.health / guide.fire.full_health, bar.size.y)), Outpost.RED)
