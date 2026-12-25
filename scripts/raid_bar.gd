class_name RaidBar
extends Control
## Top middle: a dot for each raid, filled once beaten. Beside them, the seconds until
## something happens (white: smoke, orange: attack) or, in red, how many raiders are left.

const GAP := 20.0
const GATHERING_COLOR := Color(1.0, 0.65, 0.2)
const FIGHT_COLOR := Color(1.0, 0.4, 0.32)

var raids: Raids


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var total := Raids.RAIDS.size()
	var x := size.x / 2.0 - (total * GAP + 50.0) / 2.0 + GAP / 2.0
	var color := Color.WHITE
	if raids.phase == Raids.Phase.GATHERING:
		color = GATHERING_COLOR
	elif raids.phase == Raids.Phase.FIGHT:
		color = FIGHT_COLOR
	for i in total:
		var at := Vector2(x + i * GAP, 14)
		draw_circle(at, 7.0, Color(0, 0, 0, 0.45), true, -1, true)
		if i + 1 < raids.number:
			draw_circle(at, 5.0, Worker.ACCENT, true, -1, true)
		else:
			draw_arc(at, 5.0, 0, TAU, 20, color if i + 1 == raids.number else Color(1, 1, 1, 0.4), 2.0, true)
	var icon := Vector2(x + total * GAP + 4.0, 14)
	if raids.phase == Raids.Phase.FIGHT:
		Icons.person(self, icon, color)
		Icons.number(self, icon + Vector2(13, 7), str(raids.raiders_left()), color)
	else:
		Icons.clock(self, icon, color)
		Icons.number(self, icon + Vector2(13, 7), str(ceili(maxf(raids.clock, 0.0))), color)
