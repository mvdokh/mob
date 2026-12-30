class_name Map
extends Control
## The whole island, seen from above, with everyone on it. What nobody has walked past stays
## dark. The wheel zooms and dragging moves it. Click one of your fires to go there, along
## with whoever is following you. The game goes on meanwhile, and you can still walk.

signal closed

const MARGIN := 40.0
const PICK := 26.0
const SHAPE := 1.4                 ## How much wider than high the map is, if there's room.
const REFRESH := 0.5               ## Seconds between counting people and looking at what's been seen.
const WORKING := Color(1.0, 0.96, 0.86)
const FIGHTING := Color(0.45, 0.72, 1.0)
const MOST_ZOOM := 14.0
const ZOOM_STEP := 1.25
const CLOSE_UP := 2.0              ## From this zoom on, people are drawn over the fires, not under.
const CROWD := 36.0                ## People within this many pixels get one number together.
const AROUND := 40.0               ## So does everyone within this many meters of a fire.
const FEWEST := 3                  ## Fewer than this are easy to see without a number.

var site: Site
var squad: Squad
var raids: Raids
var player: Player
var scout: Scout
var _paint := ShaderMaterial.new()
var _view := Control.new()
var _ground := ColorRect.new()
var _trees := MultiMeshInstance2D.new()
var _marks := Control.new()
var _seen: ImageTexture
var _wait := 0.0
var _zoom := 1.0
var _focus := Vector2.ONE * 0.5    ## What part of the island is in the middle.
var _dragging := false
var _crowds: Array[Array] = []     ## A place, how many of your people are there, and how far they spread.
var _aimed: Beacon


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view.clip_contents = true
	_marks.draw.connect(_draw_marks)
	add_child(_view)
	for part: CanvasItem in [_ground, _trees, _marks]:
		_view.add_child(part)
	for part: Control in [_view, _ground, _marks]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


## The island's own picture is a shader, with the trees and then everything else on top.
func _add_land() -> void:
	var world := site.world
	_seen = scout.picture()
	_paint.shader = preload("res://shaders/map.gdshader")
	for entry: Array in [["heights", world.height_picture()], ["soil", world.soil_picture()], ["seen", _seen],
			["noise", Textures.noise()], ["meadow", load("res://textures/meadow.webp")], ["cliff_rock", load("res://textures/rock.webp")],
			["sea", world.plan.sea_level], ["meters", world.plan.side * WorldPlan.CELL], ["seen_scale", world.plan.side * WorldPlan.CELL / (_seen.get_width() * Scout.PATCH)]]:
		_paint.set_shader_parameter(entry[0], entry[1])
	_ground.material = _paint

	var card := QuadMesh.new()
	card.size = Vector2.ONE
	var many := MultiMesh.new()
	many.use_custom_data = true
	many.mesh = card
	many.instance_count = world.plan.trees.size()
	for t in many.instance_count:
		var at := share(world.plan.trees[t])
		var luck := fposmod(world.plan.trees[t].x * 7.31 + world.plan.trees[t].z * 3.17, 1.0)
		var wide := (4.4 + 2.6 * luck) / (world.plan.side * WorldPlan.CELL)
		many.set_instance_transform_2d(t, Transform2D(Vector2(wide, 0), Vector2(0, wide), at))
		many.set_instance_custom_data(t, Color(at.x, at.y, luck, 0))
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/map_tree.gdshader")
	leaves.set_shader_parameter("seen", _seen)
	leaves.set_shader_parameter("seen_scale", _paint.get_shader_parameter("seen_scale"))
	_trees.multimesh = many
	_trees.material = leaves


func open() -> void:
	if not _seen:
		_add_land()
	_zoom = 1.0
	_focus = Vector2.ONE * 0.5
	_dragging = false
	_wait = 0.0
	visible = true
	player.reading = true
	_fit()


func close() -> void:
	put_away()
	closed.emit()


## Closes it without going back to the game.
func put_away() -> void:
	visible = false
	player.reading = false


func _process(delta: float) -> void:
	if not visible:
		return
	if player.down:
		close()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		scout.update(_seen)
		_count_crowds()
	_fit()
	_aimed = _pick(get_local_mouse_position())
	_marks.queue_redraw()


## Puts the picture where the zoom and the mouse want it, and hides what's outside the panel.
func _fit() -> void:
	var panel := _panel()
	var frame := _frame()
	_view.position = panel.position
	_view.size = panel.size
	_ground.size = panel.size
	_marks.position = -panel.position
	_marks.size = size
	_paint.set_shader_parameter("frame", Vector4(frame.position.x - panel.position.x, frame.position.y - panel.position.y, frame.size.x, frame.size.y))
	_trees.position = frame.position - panel.position
	_trees.scale = frame.size


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("map") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _dragging:
		_look_at(_focus - event.relative / _frame().size.x)
		accept_event()
	if not event is InputEventMouseButton:
		return
	accept_event()
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP when event.pressed:
			_zoom_to(_zoom * ZOOM_STEP, event.position)
		MOUSE_BUTTON_WHEEL_DOWN when event.pressed:
			_zoom_to(_zoom / ZOOM_STEP, event.position)
		MOUSE_BUTTON_LEFT:
			var fire := _pick(event.position)
			_dragging = event.pressed and not fire
			if event.pressed and fire and player.travel(fire, squad):
				close()


## Zooms in or out around the mouse.
func _zoom_to(zoom: float, mouse: Vector2) -> void:
	var before := (mouse - _frame().position) / _frame().size.x
	_zoom = clampf(zoom, 1.0, MOST_ZOOM)
	_look_at(before + (size / 2.0 - mouse) / _frame().size.x)
	_count_crowds()


func _look_at(part: Vector2) -> void:
	var slack := 0.5 - 0.5 / _zoom
	_focus = part.clamp(Vector2.ONE * (0.5 - slack), Vector2.ONE * (0.5 + slack))


## The part of the screen the map takes up. You can still see what's going on beside it.
func _panel() -> Rect2:
	var high := size.y - MARGIN * 2.0
	var wide := minf(size.x - MARGIN * 2.0, high * SHAPE)
	return Rect2((size - Vector2(wide, high)) / 2.0, Vector2(wide, high))


## The square the island fills. Zoomed in, it's bigger than the panel.
func _frame() -> Rect2:
	var wide := _panel().size.y * _zoom
	return Rect2(size / 2.0 - _focus * wide, Vector2.ONE * wide)


## Where something is on the island, from 0 to 1 each way.
func share(at: Vector3) -> Vector2:
	var plan := site.world.plan
	return (Vector2(at.x - plan.origin.x, at.z - plan.origin.y) / WorldPlan.CELL + Vector2.ONE * 0.5) / plan.side


func place(at: Vector3) -> Vector2:
	var frame := _frame()
	return frame.position + share(at) * frame.size.x


## Puts people who are close together under one number, so nobody is hidden by an icon.
## Those around one of your fires are counted together.
func _count_crowds() -> void:
	_crowds.clear()
	var left := squad.workers.duplicate()
	for fire: Beacon in [site.beacon] + site.lit_outposts():
		_take_crowd(left, fire.global_position, AROUND)
	while not left.is_empty():
		_take_crowd(left, left[0].global_position)


func _take_crowd(left: Array, middle: Vector3, around := 0.0) -> void:
	var reach := maxf(CROWD, place(middle).distance_to(place(middle + Vector3.RIGHT * around)))
	var here := left.filter(func(w) -> bool: return place(w.global_position).distance_to(place(middle)) < reach)
	var edge := 0.0
	for w: Worker in here:
		edge = maxf(edge, place(w.global_position).x - place(middle).x)
		left.erase(w)
	if here.size() >= (1 if around > 0.0 else FEWEST):
		_crowds.append([middle, here.size(), maxf(edge + 8.0, 17.0)])


func _pick(mouse: Vector2) -> Beacon:
	var best: Beacon = null
	var closest := PICK
	for fire: Beacon in [site.beacon] + site.lit_outposts():
		var off := place(fire.global_position).distance_to(mouse)
		if off < closest:
			best = fire
			closest = off
	return best


## Drawn in screen coordinates, but only the part inside the panel shows.
func _draw_marks() -> void:
	var panel := _panel()
	if _zoom >= CLOSE_UP:
		_draw_roofs()
	for house in site.buildings:
		if house.known and not house.is_empty():
			Icons.house(_marks, place(house.global_position) - Vector2(0, _zoom * 2.0 if _zoom >= CLOSE_UP else 0.0), Worker.ACCENT if house.has_gift() else Color(0.85, 0.85, 0.85))
	for fire in site.outposts:
		if fire.known and not fire.is_lit():
			var at := place(fire.global_position)
			if fire.red:
				Icons.flame(_marks, at, Outpost.RED.lightened(0.15))
			else:
				_marks.draw_arc(at, 5.0, 0, TAU, 20, Color(1, 1, 1, 0.75), 2.0, true)
	for camp in site.red_camps():
		var at := place(camp.global_position)
		_marks.draw_circle(at, 15.0, Color(0, 0, 0, 0.55), true, -1, true)
		_marks.draw_arc(at, 15.0, 0, TAU, 32, Outpost.RED.lightened(0.15), 3.0, true)
		Icons.flame(_marks, at, Outpost.RED.lightened(0.15))
		_draw_need(camp, at + Vector2(0, 32))
	if raids.phase == Raids.Phase.GATHERING:
		for at in raids.camps:
			Icons.cross(_marks, place(at), Guide.HOT)
	for raider: Raider in raids.attackers():
		dot(_marks, place(raider.global_position), Guide.HOT, 7.0 + _zoom)
	if _zoom < CLOSE_UP:
		_draw_people()
	for crowd in _crowds:  # Under the fires, and out of the way of the word above your home.
		var is_home: bool = crowd[0] == site.beacon.global_position
		_draw_count(place(crowd[0]) + Vector2(crowd[2], 15.0 if is_home else -13.0), crowd[1])
	for fire in site.lit_outposts():
		_draw_fire(fire)
	_draw_fire(site.beacon)
	if _zoom >= CLOSE_UP:
		_draw_people()
	draw_you(_marks, place(player.global_position), player)
	_draw_legend()
	var text := "Raiders are too close" if player.is_in_danger() else "Click one of your fires to go there, scroll to zoom"
	var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	Icons.number(_marks, Vector2((size.x - wide) / 2.0, panel.end.y - 18), text, Guide.HOT if player.is_in_danger() else Worker.ACCENT, 22)
	_marks.draw_rect(panel.grow(-1.0), Color(0.85, 0.78, 0.62, 0.8), false, 2.0)


## Close up, houses are as big as they are.
func _draw_roofs() -> void:
	var scale_ := _frame().size.x / (site.world.plan.side * WorldPlan.CELL)
	for house in site.buildings:
		if house.known:
			var shape := Building.SHAPES[house.kind] + Vector3(1.0, 0, 1.0)
			_draw_roof(house.global_position, Vector2(shape.x, shape.z) * scale_, -house.turn, Color(0.42, 0.29, 0.20))
	for i in site.hut_count():
		_marks.draw_circle(place(site.world.plan.huts[i]), 2.1 * scale_, Color(0.30, 0.23, 0.12), true, -1, true)
		_marks.draw_circle(place(site.world.plan.huts[i]) - Vector2.ONE * 0.35 * scale_, 1.5 * scale_, Color(0.68, 0.55, 0.32), true, -1, true)


func _draw_roof(at: Vector3, wide: Vector2, turn: float, color: Color) -> void:
	_marks.draw_set_transform(place(at), turn)
	_marks.draw_rect(Rect2(-wide / 2.0 + Vector2.ONE * 2.0, wide), Color(0, 0, 0, 0.35))
	_marks.draw_rect(Rect2(-wide / 2.0, Vector2(wide.x, wide.y / 2.0)), color.lightened(0.18))
	_marks.draw_rect(Rect2(Vector2(-wide.x / 2.0, 0), Vector2(wide.x, wide.y / 2.0)), color.darkened(0.15))
	_marks.draw_set_transform(Vector2.ZERO, 0.0)


## How many fighters to bring. Gold once you have them.
func _draw_need(camp: Stronghold, at: Vector2) -> void:
	var need := camp.fighters_needed()
	var color := Worker.ACCENT if squad.fighters().size() >= need else Color.WHITE
	Icons.spear(_marks, at + Vector2(-10, -6), color)
	Icons.number(_marks, at + Vector2(0, 0), str(need), color, 16)


func _draw_fire(fire: Beacon) -> void:
	var at := place(fire.global_position)
	var is_home := fire == site.beacon
	var reach := (17.0 if is_home else 12.0) + (4.0 if fire == _aimed else 0.0)
	_marks.draw_circle(at, reach, Color(0, 0, 0, 0.65), true, -1, true)
	_marks.draw_arc(at, reach, 0, TAU, 32, Color.WHITE if fire == _aimed else Worker.ACCENT, 3.0 if fire == _aimed else 2.0, true)
	Icons.flame(_marks, at, Worker.ACCENT)
	if is_home:
		var font := get_theme_default_font()
		var wide := font.get_string_size("Home", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		Icons.number(_marks, at + Vector2(-wide / 2.0, -24), "Home", Color.WHITE, 16)


func _draw_people() -> void:
	for w in squad.workers:
		dot(_marks, place(w.global_position), color_of(w), 7.0 + _zoom)


func _draw_count(at: Vector2, count: int) -> void:
	var wide := 17.0 if count < 10 else 26.0
	_marks.draw_rect(Rect2(at - Vector2(0, 10), Vector2(wide, 20)), Color(0.05, 0.05, 0.06, 0.85))
	_marks.draw_string(get_theme_default_font(), at + Vector2(0, 6), str(count), HORIZONTAL_ALIGNMENT_CENTER, wide, 16)


## What the colors mean, with how many of each there are.
func _draw_legend() -> void:
	var counts: Dictionary[Color, int] = {WORKING: 0, FIGHTING: 0, Commander.ORDER_COLOR: 0}
	for w in squad.workers:
		counts[color_of(w)] += 1
	var corner := Vector2(_panel().position.x, _panel().end.y)
	_marks.draw_rect(Rect2(corner + Vector2(10, -126), Vector2(104, 116)), Color(0.05, 0.05, 0.06, 0.7))
	var y := corner.y - 30.0
	for color: Color in [Commander.ORDER_COLOR, FIGHTING, WORKING]:
		var at := Vector2(corner.x + 30.0, y)
		dot(_marks, at, color, 13.0)
		if color == WORKING:
			Icons.axe(_marks, at + Vector2(24, 0), Color.WHITE)
		elif color == FIGHTING:
			Icons.spear(_marks, at + Vector2(24, 0), Color.WHITE)
		else:
			Icons.flag(_marks, at + Vector2(24, 0), Color.WHITE)
		Icons.number(_marks, at + Vector2(42, 7), str(counts[color]), Color.WHITE, 20)
		y -= 34.0


## With you or picked, a fighter, or someone at work.
static func color_of(w: Worker) -> Color:
	if w.selected or w.order == Worker.Order.FOLLOW:
		return Commander.ORDER_COLOR
	return FIGHTING if w.armed else WORKING


static var _dot: ImageTexture

## Drawing one small picture many times is much quicker than drawing many circles.
static func dot(on: CanvasItem, at: Vector2, color: Color, wide: float) -> void:
	if not _dot:
		var picture := Image.create(32, 32, true, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var off := Vector2(x - 15.5, y - 15.5).length()
				picture.set_pixel(x, y, Color(Color.WHITE * (1.0 - smoothstep(9.5, 11.0, off)), 1.0 - smoothstep(14.0, 15.5, off)))
		picture.generate_mipmaps()
		_dot = ImageTexture.create_from_image(picture)
	on.draw_texture_rect(_dot, Rect2(at - Vector2.ONE * wide / 2.0, Vector2.ONE * wide), false, color)


static func draw_you(on: CanvasItem, at: Vector2, you: Player, scale := 1.0) -> void:
	var ahead := Vector2(-you.global_basis.z.x, -you.global_basis.z.z).normalized() * scale
	var side := ahead.orthogonal()
	on.draw_colored_polygon(PackedVector2Array([at + ahead * 17, at - ahead * 11 + side * 11, at - ahead * 5, at - ahead * 11 - side * 11]), Color(0, 0, 0, 0.8))
	on.draw_colored_polygon(PackedVector2Array([at + ahead * 13, at - ahead * 8 + side * 8, at - ahead * 3, at - ahead * 8 - side * 8]), Color.WHITE)
