class_name PeoplePanel
extends Control
## Bottom left: the three keys that matter, with how many people each one covers, and a
## row showing what everyone is busy with.

const ROW := Vector2(150, 36)
const GAP := 6.0
const DIM := Color(1, 1, 1, 0.4)
const JOBS: Array[Worker.Doing] = [
	Worker.Doing.FARMING, Worker.Doing.GATHERING, Worker.Doing.BUILDING, Worker.Doing.FIGHTING, Worker.Doing.YOURS,
]

var squad: Squad
var site: Site


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var people := squad.workers.size()
	var chosen := squad.selection()
	var full := people >= site.room()
	var can_add := not full and site.supplies >= site.person_price()

	var y := size.y - ROW.y
	_draw_jobs(y)
	y -= ROW.y + GAP
	_draw_key(y, "G", squad.is_selected(squad.fighters()))
	Icons.spear(self, Vector2(48, y + 18), Color.WHITE)
	Icons.number(self, Vector2(108, y + 24), str(squad.fighters().size()), Color.WHITE, 17)
	y -= ROW.y + GAP
	var all := people > 0 and chosen.size() == people
	_draw_key(y, "Q", all)
	Icons.number(self, Vector2(40, y + 24), "Mob", Color.WHITE, 17)
	Icons.number(self, Vector2(108, y + 24), str(people) if all or not chosen else "%d/%d" % [chosen.size(), people], Color.WHITE if all or not chosen else Worker.ACCENT, 17)
	y -= ROW.y + GAP
	_draw_key(y, "E", false, can_add)
	Icons.person(self, Vector2(46, y + 18), Color.WHITE if can_add else DIM)
	Icons.plus(self, Vector2(60, y + 13), Worker.ACCENT if can_add else DIM)
	Icons.sack(self, Vector2(92, y + 18), Worker.ACCENT if can_add else DIM)
	Icons.number(self, Vector2(108, y + 24), str(site.person_price()), Color.WHITE if can_add else DIM, 17)


func _draw_key(y: float, key: String, selected: bool, active := true) -> void:
	draw_rect(Rect2(0, y, ROW.x, ROW.y), Color(0.08, 0.08, 0.09, 0.6))
	if selected:
		draw_rect(Rect2(1, y + 1, ROW.x - 2, ROW.y - 2), Worker.ACCENT, false, 2.0)
	draw_rect(Rect2(6, y + 6, 24, 24), Worker.ACCENT if selected else Color(0.3, 0.3, 0.32) if active else Color(0.2, 0.2, 0.21))
	var ink := Color(0.1, 0.08, 0.05) if selected else Color.WHITE if active else DIM
	draw_string(get_theme_default_font(), Vector2(6, y + 24), key, HORIZONTAL_ALIGNMENT_CENTER, 24, 16, ink)


func _draw_jobs(y: float) -> void:
	var counts := {}
	for w in squad.workers:
		counts[w.doing()] = counts.get(w.doing(), 0) + 1
	var x := 12.0
	for job in JOBS:
		if not counts.has(job):
			continue
		var at := Vector2(x, y + 18)
		match job:
			Worker.Doing.FARMING: Icons.wheat(self, at, Color(0.93, 0.80, 0.35))
			Worker.Doing.GATHERING: Icons.axe(self, at, Color.WHITE)
			Worker.Doing.BUILDING: Icons.hammer(self, at, Color.WHITE)
			Worker.Doing.FIGHTING: Icons.cross(self, at, Guide.HOT)
			Worker.Doing.YOURS: Icons.flag(self, at, Commander.ORDER_COLOR)
		Icons.number(self, at + Vector2(11, 6), str(counts[job]), Color.WHITE, 16)
		x += 42.0
