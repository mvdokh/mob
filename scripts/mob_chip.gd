class_name MobChip
extends Control
## Sits above the roster. Lights up while everyone is selected.

var squad: Squad


func _init() -> void:
	custom_minimum_size = WorkerChip.CHIP_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	WorkerChip.draw_badge(self, "Q", squad.is_mob_selected())
	draw_string(get_theme_default_font(), Vector2(40, 24), "Mob", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
