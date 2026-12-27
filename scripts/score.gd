class_name Score
extends Control
## Top middle: how many fires you hold, and a red flame for each camp you still have to beat.
## Between them, the seconds until something happens (white: smoke, orange: attack) or how
## many raiders are left.

const GATHERING_COLOR := Color(1.0, 0.65, 0.2)

var raids: Raids
var site: Site


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var middle := size.x / 2.0
	Icons.flame(self, Vector2(middle - 118, 14), Worker.ACCENT)
	Icons.number(self, Vector2(middle - 102, 22), str(site.lit_outposts().size() + 1), Worker.ACCENT, 22)
	for i in site.camps.size():
		var at := Vector2(middle + 118 - 20.0 * (site.camps.size() - 1 - i), 14)
		Icons.flame(self, at, Outpost.RED.lightened(0.15) if site.camps[i].red else Color(1, 1, 1, 0.22))
	var icon := Vector2(middle - 30, 14)
	if raids.phase == Raids.Phase.FIGHT:
		Icons.person(self, icon, Guide.HOT)
		Icons.number(self, icon + Vector2(13, 7), str(raids.raiders_left()), Guide.HOT)
	else:
		var color := GATHERING_COLOR if raids.phase == Raids.Phase.GATHERING else Color.WHITE
		Icons.clock(self, icon, color)
		Icons.number(self, icon + Vector2(13, 7), str(ceili(maxf(raids.clock, 0.0))), color)
