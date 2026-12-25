class_name WorkerChip
extends Control
## One roster row: number, what they're doing, an arrow pointing to them, and a health
## line once they're hurt. A spear mark means they're armed. No symbol means they're free.

const CHIP_SIZE := Vector2(100, 36)

var worker: Worker
var camera: Camera3D


func _init() -> void:
	custom_minimum_size = CHIP_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## The dark row with a key in a square, bright when selected.
static func draw_badge(on: Control, key: String, selected: bool) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, CHIP_SIZE), Color(0.08, 0.08, 0.09, 0.6))
	if selected:
		on.draw_rect(Rect2(Vector2.ONE, CHIP_SIZE - Vector2.ONE * 2), Worker.ACCENT, false, 2.0)
	on.draw_rect(Rect2(6, 6, 24, 24), Worker.ACCENT if selected else Color(0.3, 0.3, 0.32))
	var ink := Color(0.1, 0.08, 0.05) if selected else Color.WHITE
	on.draw_string(on.get_theme_default_font(), Vector2(6, 24), key, HORIZONTAL_ALIGNMENT_CENTER, 24, 16, ink)


func _draw() -> void:
	draw_badge(self, str(worker.number), worker.selected)
	if worker.armed:
		draw_line(Vector2(37.5, 28), Vector2(37.5, 13), Color(0.8, 0.84, 0.9), 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(37.5, 6), Vector2(40.5, 14), Vector2(34.5, 14)]), Color(0.8, 0.84, 0.9))
	var icon := Vector2(56, 18)
	match worker.doing():
		Worker.Doing.MOVING: Icons.chevrons(self, icon, Color(1, 1, 1, 0.8))
		Worker.Doing.WORKING: Icons.hammer(self, icon, Color(1, 1, 1, 0.8))
		Worker.Doing.WAITING: Icons.dots(self, icon, Worker.ACCENT)
		Worker.Doing.FIGHTING: Icons.cross(self, icon, Color(1, 0.4, 0.32))
	if worker.health < worker.max_health:
		var ratio := clampf(float(worker.health) / worker.max_health, 0.0, 1.0)
		draw_rect(Rect2(3, CHIP_SIZE.y - 5, (CHIP_SIZE.x - 6) * ratio, 3), Color(1, 0.35, 0.25))

	# Up means straight ahead.
	var to := worker.global_position - camera.global_position
	var forward := -camera.global_basis.z
	draw_set_transform(Vector2(82, 18), Vector2(forward.x, forward.z).angle_to(Vector2(to.x, to.z)))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(6, 7), Vector2(0, 3), Vector2(-6, 7)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO)
