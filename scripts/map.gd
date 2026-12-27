class_name Map
extends Control
## The whole island, seen from above. What nobody has walked past stays dark. Click one of
## your fires to go there, along with whoever is following you. The game waits meanwhile.

signal closed

const MARGIN := 52.0
const PICK := 26.0
const COLORS: Array[Color] = [Color(0.56, 0.60, 0.33), Color(0.29, 0.42, 0.24), Color(0.58, 0.55, 0.50), Color(0.42, 0.47, 0.37)]
const SEA := Color(0.16, 0.27, 0.34)
const ROAD := Color(0.72, 0.62, 0.44)
const UNSEEN := Color(0.07, 0.07, 0.08)

var site: Site
var squad: Squad
var raids: Raids
var player: Player
var scout: Scout
var _land: ImageTexture
var _dark: ImageTexture
var _aimed: Beacon


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open() -> void:
	if not _land:
		_land = _draw_land(site.world.plan)
	_dark = scout.shade(UNSEEN)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if visible:
		_aimed = _pick(get_local_mouse_position())
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("map") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	var fire := _pick(event.position)
	if not fire:
		return
	if player.travel(fire, squad):
		close()


## The square the island fills.
func _frame() -> Rect2:
	var wide := minf(size.x, size.y) - MARGIN * 2.0
	return Rect2((size.x - wide) / 2.0, (size.y - wide) / 2.0, wide, wide)


func place(at: Vector3) -> Vector2:
	var plan := site.world.plan
	var frame := _frame()
	return frame.position + Vector2(at.x - plan.origin.x, at.z - plan.origin.y) / ((plan.side - 1) * WorldPlan.CELL) * frame.size.x


func _pick(mouse: Vector2) -> Beacon:
	var best: Beacon = null
	var closest := PICK
	for fire: Beacon in [site.beacon] + site.lit_outposts():
		var off := place(fire.global_position).distance_to(mouse)
		if off < closest:
			best = fire
			closest = off
	return best


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.06, 0.92))
	var frame := _frame()
	draw_texture_rect(_land, frame, false)
	draw_texture_rect(_dark, frame, false)
	for house in site.buildings:
		if house.known and not house.is_empty():
			Icons.house(self, place(house.global_position), Worker.ACCENT if house.has_gift() else Color(0.85, 0.85, 0.85))
	for fire in site.outposts:
		if fire.known and not fire.is_lit():
			var at := place(fire.global_position)
			if fire.red:
				Icons.flame(self, at, Outpost.RED.lightened(0.15))
			else:
				draw_arc(at, 5.0, 0, TAU, 20, Color(1, 1, 1, 0.75), 2.0, true)
	for camp in site.red_camps():
		var at := place(camp.global_position)
		draw_circle(at, 15.0, Color(0, 0, 0, 0.55), true, -1, true)
		draw_arc(at, 15.0, 0, TAU, 32, Outpost.RED.lightened(0.15), 3.0, true)
		Icons.flame(self, at, Outpost.RED.lightened(0.15))
		_draw_need(camp, at + Vector2(0, 32))
	if raids.phase == Raids.Phase.GATHERING:
		for at in raids.camps:
			Icons.cross(self, place(at), Guide.HOT)
	for raider: Raider in raids.party():
		draw_circle(place(raider.global_position), 2.5, Guide.HOT, true, -1, true)
	for w in squad.workers:
		draw_circle(place(w.global_position), 2.5, Commander.ORDER_COLOR if w.selected or w.order == Worker.Order.FOLLOW else Color(0.95, 0.95, 0.95), true, -1, true)
	for fire in site.lit_outposts():
		_draw_fire(fire)
	_draw_fire(site.beacon)
	_draw_you()
	var text := "Raiders are too close" if player.is_in_danger() else "Click one of your fires to go there"
	var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	Icons.number(self, Vector2((size.x - wide) / 2.0, size.y - 24), text, Guide.HOT if player.is_in_danger() else Worker.ACCENT, 22)


## How many fighters to bring. Gold once you have them.
func _draw_need(camp: Stronghold, at: Vector2) -> void:
	var need := camp.fighters_needed()
	var color := Worker.ACCENT if squad.fighters().size() >= need else Color.WHITE
	Icons.spear(self, at + Vector2(-10, -6), color)
	Icons.number(self, at + Vector2(0, 0), str(need), color, 16)


func _draw_fire(fire: Beacon) -> void:
	var at := place(fire.global_position)
	var is_home := fire == site.beacon
	var reach := (17.0 if is_home else 12.0) + (4.0 if fire == _aimed else 0.0)
	draw_circle(at, reach, Color(0, 0, 0, 0.65), true, -1, true)
	draw_arc(at, reach, 0, TAU, 32, Color.WHITE if fire == _aimed else Worker.ACCENT, 3.0 if fire == _aimed else 2.0, true)
	Icons.flame(self, at, Worker.ACCENT)
	if is_home:
		var font := get_theme_default_font()
		var wide := font.get_string_size("Home", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		Icons.number(self, at + Vector2(-wide / 2.0, -24), "Home", Color.WHITE, 16)


func _draw_you() -> void:
	var at := place(player.global_position)
	var ahead := Vector2(-player.global_basis.z.x, -player.global_basis.z.z).normalized()
	var side := ahead.orthogonal()
	draw_colored_polygon(PackedVector2Array([at + ahead * 17, at - ahead * 11 + side * 11, at - ahead * 5, at - ahead * 11 - side * 11]), Color(0, 0, 0, 0.8))
	draw_colored_polygon(PackedVector2Array([at + ahead * 13, at - ahead * 8 + side * 8, at - ahead * 3, at - ahead * 8 - side * 8]), Color.WHITE)


## Biomes, lit from the northwest so hills stand out.
static func _draw_land(plan: WorldPlan) -> ImageTexture:
	var side := plan.side
	var data := PackedByteArray()
	data.resize(side * side * 3)
	for i in plan.heights.size():
		var height := plan.heights[i] - plan.sea_level
		var color := SEA.darkened(clampf(-height * 0.05, 0.0, 0.35))
		if height > 0.0:
			color = ROAD if plan.roads[i] else COLORS[plan.biomes[i]]
			if i > side:
				var light := clampf((plan.heights[i] - plan.heights[i - side - 1]) * 0.11, -0.45, 0.45)
				color = color.lightened(light) if light > 0.0 else color.darkened(-light)
		data[i * 3] = int(color.r * 255)
		data[i * 3 + 1] = int(color.g * 255)
		data[i * 3 + 2] = int(color.b * 255)
	return ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RGB8, data))
