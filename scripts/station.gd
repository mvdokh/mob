class_name Station
extends Node3D
## A place you can send people to. Where you put someone decides what they do, so
## there are no menus: farm at a farm, shoot from a tower, take a spear at the armory.
## An unbuilt station is a plot: whoever arrives pays the cost and builds it.

const PICK_LAYER := 8
const SOLID_LAYER := 16
const BUILD_TIME := 6.0
const OUTLINE_COLOR := Color(0.25, 0.85, 0.8)

@export var title := "Station"
@export var slots := 1
@export var cost := 0               ## Supplies to build it. Unused if it starts built.
@export var built := true
@export var size := Vector3(3, 2, 3)  ## The area you can point at.
@export var solid := false          ## Workers path around it, and you bump into it once built.

var crew: Array[Worker] = []        ## Everyone assigned here, including people on their way.
var highlighted := false            ## You're pointing at it.

var _paid := false
var _progress := 0.0
var _label := Label3D.new()
var _outline := Node3D.new()

@onready var site: Site = get_parent()


func _ready() -> void:
	Shapes.body(self, size, PICK_LAYER)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 30
	_label.outline_size = 12
	_label.position.y = _label_height()
	_label.no_depth_test = true
	add_child(_label)
	_add_outline()
	_rebuild_look()


# --- What each kind of station fills in ---

## Builds the visible model for the current state under `parent`.
func _model(_parent: Node3D) -> void:
	pass


func _work(_present: Array[Worker], _delta: float) -> void:
	pass


## Where the nth crew member stands.
func _spot(_index: int) -> Vector3:
	return entry_point()


## The few characters after the name.
func _status() -> String:
	return "%d/%d" % [present().size(), slots]


# --- Shared behavior ---

## True if `worker` can't start until there are more supplies.
func is_waiting(_worker: Worker) -> bool:
	return not built and not _paid


## What building costs right now. Wood nearby makes it cheaper.
func price() -> int:
	return ceili(cost * site.build_factor())


func _finished() -> void:
	pass


func _label_height() -> float:
	return maxf(size.y + 0.9, 3.4)


func accepts(worker: Worker) -> bool:
	return not worker.armed


func free_slots() -> int:
	return slots - crew.size()


func present() -> Array[Worker]:
	return crew.filter(func(w: Worker) -> bool: return w.order == Worker.Order.WORK)


func assign(worker: Worker) -> void:
	var spot := _spot(crew.size())
	worker.go_to(spot, self)
	crew.append(worker)


func release(worker: Worker) -> void:
	crew.erase(worker)


func arrive(_worker: Worker) -> void:
	pass


## Ground beside the station, on the side facing the beacon.
func entry_point() -> Vector3:
	var inward := -global_position
	inward.y = 0
	var direction := inward.normalized() if inward.length() > 1.0 else Vector3.BACK
	return site.world.walkable_point(global_position + direction * (radius() + 0.9))


func radius() -> float:
	return maxf(size.x, size.z) / 2.0


func _physics_process(delta: float) -> void:
	var here := present()
	if not here.is_empty():
		if built:
			_work(here, delta)
		else:
			_construct(here, delta)
	_refresh_label()


## Names only show while you point. Red means you can't afford it yet.
func _refresh_label() -> void:
	_outline.visible = highlighted
	_label.visible = highlighted
	if not highlighted:
		return
	_label.text = ("%s  %s" % [title, _status() if built else _build_status()]).replace("  \n", "\n").strip_edges()
	var too_dear := not built and not _paid and site.supplies < price()
	_label.modulate = Hud.TOO_DEAR if too_dear else Worker.ACCENT


func _add_outline() -> void:
	add_child(_outline)
	var x := size.x / 2.0 + 0.3
	var z := size.z / 2.0 + 0.3
	for side: float in [-1.0, 1.0]:
		for bar: MeshInstance3D in [
			Shapes.box(_outline, Vector3(x * 2 + 0.12, 0.06, 0.12), Vector3(0, 0.06, side * z), OUTLINE_COLOR),
			Shapes.box(_outline, Vector3(0.12, 0.06, z * 2), Vector3(side * x, 0.06, 0), OUTLINE_COLOR),
		]:
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bar.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _construct(here: Array[Worker], delta: float) -> void:
	if not _paid:
		_paid = site.spend(price())
		return
	_progress += delta * here.size() / BUILD_TIME
	if _progress >= 1.0:
		built = true
		_finished()
		_rebuild_look()
		for w in here:
			arrive(w)


func _build_status() -> String:
	if _paid:
		return "%d%%" % roundi(_progress * 100)
	return str(price())


func _rebuild_look() -> void:
	var old := get_node_or_null("Model")
	if old:
		remove_child(old)
		old.queue_free()
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	_model(model)
	_label.position.y = _label_height()
	if solid and built:
		Shapes.body(model, size, SOLID_LAYER)
