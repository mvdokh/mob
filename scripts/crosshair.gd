extends Control
## A dot that opens into a ring: yellow over a worker, teal over a fire you can send
## someone to, red over anything you can attack.

@export var commander: Commander


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, 3.0, Color(0, 0, 0, 0.5))
	draw_circle(c, 2.0, Color.WHITE)
	var left := commander.player.fuel / Player.FUEL
	if left < 1.0:  # What's left in the jetpack.
		draw_arc(c, 24.0, PI * 0.25, PI * 0.75, 20, Color(0, 0, 0, 0.45), 5.0, true)
		draw_arc(c, 24.0, PI * 0.75 - PI * 0.5 * left, PI * 0.75, 20, Guide.HOT if left < 0.25 else Color.WHITE, 3.0, true)
	var fire := commander.aim_station as Outpost
	if commander.aimed_pickup:
		draw_arc(c, 12.0, 0, TAU, 32, Worker.ACCENT, 2.5, true)
	elif commander.aimed_raider or commander.player.target_in_reach() or commander.player.raider_in_sight() or (fire and fire.red):
		draw_arc(c, 12.0, 0, TAU, 32, Guide.HOT, 2.5, true)
	elif fire or commander.aim_station is Building:
		draw_arc(c, 12.0, 0, TAU, 32, Commander.ORDER_COLOR, 2.5, true)
	elif commander.hovered:
		draw_arc(c, 12.0, 0, TAU, 32, Worker.ACCENT, 2.0, true)
