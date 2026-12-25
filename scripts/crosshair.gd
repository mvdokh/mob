extends Control
## A dot that opens into a ring: yellow over a worker, red over a raider.

@export var commander: Commander


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, 3.0, Color(0, 0, 0, 0.5))
	draw_circle(c, 2.0, Color.WHITE)
	if commander.aimed_raider or commander.player.raider_in_reach():
		draw_arc(c, 12.0, 0, TAU, 32, RaidBar.FIGHT_COLOR, 2.5, true)
	elif commander.hovered:
		draw_arc(c, 12.0, 0, TAU, 32, Worker.ACCENT, 2.0, true)
