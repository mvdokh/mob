class_name Station
extends Node3D
## A place you can send people to. Where you put someone decides what they do, so
## there are no menus: farm at a farm, shoot from a tower, take a spear at the armory.
## An unbuilt station is a plot. Sending someone pays for it, and they build it.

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
var _refund := 0
var _progress := 0.0
var _outline := Node3D.new()

@onready var site: Site = get_parent()


func _ready() -> void:
	Shapes.body(self, size, PICK_LAYER)
	_add_outline()
	_outline.visible = false
	_rebuild_look()


# --- What each kind of station fills in ---

## Builds the visible model for the current state under `parent`.
func _model(_parent: Node3D) -> void:
	pass


func _work(_present: Array[Worker], _delta: float) -> void:
	pass


## What someone working here looks like they're doing, once it's built.
func _act() -> Puppet.Act:
	return Puppet.Act.NONE


func _build_act() -> Puppet.Act:
	return Puppet.Act.HAMMER


## Where the nth crew member stands.
func _spot(_index: int) -> Vector3:
	return entry_point()


## The few characters after the name.
func _status() -> String:
	return "%d/%d" % [present().size(), slots]


## Other solid things that belong to it, which people have to walk around.
func blockers() -> Array[Vector3]:
	return []


# --- Shared behavior ---

func act() -> Puppet.Act:
	return _act() if built else _build_act()


## Whether sending someone is possible: it's built, paid for, or you can pay for it now.
func is_affordable() -> bool:
	return built or _paid or site.supplies >= price()


## What building costs right now. Wood nearby makes it cheaper.
func price() -> int:
	return ceili(cost * site.build_factor())


func _finished() -> void:
	pass


## Whether it takes up space.
func _is_standing() -> bool:
	return solid and built


func accepts(worker: Worker) -> bool:
	return not worker.armed


func free_slots() -> int:
	return slots - crew.size()


## In all of the game, unnamed functions don't name the class of what they're given. Godot has
## been seen to turn away real workers there, now and then, for the whole time a game is open.
func present() -> Array[Worker]:
	return crew.filter(func(w) -> bool: return w.order == Worker.Order.WORK)


## Check is_affordable() first.
func assign(worker: Worker) -> void:
	if not built and not _paid:
		_paid = site.spend(price())
		_refund = price()
	var spot := _spot(crew.size())
	worker.go_to(spot, self)
	crew.append(worker)


## Paid for, but not built yet.
func refundable() -> int:
	return _refund if _paid and not built else 0


## If nobody is left to build it, you get your supplies back.
func release(worker: Worker) -> void:
	crew.erase(worker)
	if crew.is_empty() and _paid and not built:
		_paid = false
		_progress = 0.0
		site.earn(_refund)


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
	_outline.visible = highlighted


## What the screen says while you point at it.
func label() -> String:
	return ("%s  %s" % [title, _status() if built else _build_status()]).replace("  \n", "\n").strip_edges()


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
	_progress += delta * here.size() / BUILD_TIME * (2.0 if site.has_tools(Items.Kind.HAMMERS) else 1.0)
	if _progress >= 1.0:
		_complete()
		for w in here:
			arrive(w)


## You swing the hammer yourself. False if you can't pay for it.
func build_by_hand(share: float) -> bool:
	if not _paid:
		_refund = price()
		if not site.spend(price()):
			return false
		_paid = true
	_progress += share
	if _progress >= 1.0:
		var here := present()
		_complete()
		for w in here:
			arrive(w)
	return true


func _complete() -> void:
	built = true
	_paid = false
	_finished()
	_rebuild_look()


func _build_status() -> String:
	if _paid:
		return "someone's coming" if present().is_empty() else "%d%%" % roundi(_progress * 100)
	return str(price()) if is_affordable() else "\nNeed %d, have %d" % [price(), site.supplies]


func _rebuild_look() -> void:
	var old := get_node_or_null("Model")
	if old:
		remove_child(old)
		old.queue_free()
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	_model(model)
	if _is_standing():
		Shapes.body(model, size, SOLID_LAYER)
