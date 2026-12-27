class_name Stock
extends Control
## Top left: supplies, and how many people you have out of how many you can house.

var site: Site
var squad: Squad


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	Icons.sack(self, Vector2(10, 12), Worker.ACCENT)
	Icons.number(self, Vector2(24, 19), str(site.supplies))
	Icons.person(self, Vector2(90, 12), Color.WHITE)
	Icons.number(self, Vector2(104, 19), "%d/%d" % [squad.workers.size(), site.room()])
