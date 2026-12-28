class_name Raids
extends Node3D
## The rival's attacks. Before each one, smoke rises where the raiders are gathering, on
## the sides of home closest to its fires. Raids get bigger and tougher over time, and
## bigger with every fire the rival holds, so taking its fires makes them smaller.

signal announced(text: String)
signal beaten_back

enum Phase { CALM, GATHERING, FIGHT }

const SIZES: Array[int] = [2, 4, 7, 10, 13, 17, 21, 25]
const GROWTH := 2                  ## After the last size above, this many more each time.
const CAMP_SHARE := 3              ## Every camp you've beaten takes this many away.
const MAX_SIZE := 40
const EXTRA_FROM := 3              ## From this raid on, every two red outposts send one more,
const MOST_EXTRA := 5              ## up to this many.
const TWO_SIDES_FROM := 3
const LATE_FROM := 6               ## After this raid they get tougher faster, so a village that
const LATE_TOUGHNESS := 2          ## never strikes back can't hold out forever.
const FIRST_CALM := 75.0
const CALM := 60.0
const GATHER := 25.0

@export var world: World
@export var site: Site
@export var raider_scene: PackedScene

var enabled := true
var waiting := false               ## The tutorial isn't over yet.
var phase := Phase.CALM
var number := 1                    ## The current or upcoming raid, counting from 1.
var clock := FIRST_CALM
var camps: Array[Vector3] = []     ## Where this raid gathers.


func raiders_left() -> int:
	return party().size()


## Everyone on the way to one of your fires, not counting guards and settlers.
func party() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"raiders").filter(func(r: Raider) -> bool: return r.duty == Raider.Duty.RAID)


func strength() -> int:
	@warning_ignore("integer_division")
	var extra := (site.red_fires().size() - site.red_camps().size()) / 2 if number >= EXTRA_FROM else 0
	var beyond := maxi(0, number - SIZES.size()) * GROWTH
	var beaten := (site.camps.size() - site.red_camps().size()) * CAMP_SHARE
	return clampi(Settings.scaled(SIZES[mini(number, SIZES.size()) - 1] + beyond + mini(extra, MOST_EXTRA) - beaten), SIZES[0], MAX_SIZE)


func sides() -> int:
	return 2 if number >= TWO_SIDES_FROM else 1


func spawn(at: Vector3, exact := false) -> Raider:
	var raider: Raider = raider_scene.instantiate()
	raider.site = site
	raider.position = at if exact else world.walkable_point(at)
	add_child(raider)
	return raider


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if waiting and phase == Phase.CALM:
		return
	clock -= delta
	match phase:
		Phase.CALM:
			if clock <= 0.0:
				_gather()
		Phase.GATHERING:
			if clock <= 0.0:
				_attack()
		Phase.FIGHT:
			if raiders_left() == 0:
				number += 1
				phase = Phase.CALM
				clock = CALM
				beaten_back.emit()


func _gather() -> void:
	phase = Phase.GATHERING
	clock = GATHER
	camps = _pick_camps(sides())
	for camp in camps:
		_add_smoke(camp)
		Sounds.play("horn", camp + Vector3.UP * 3.0, 4.0, 70.0)  # You can hear which way it is.
	announced.emit("Raid coming")


func _add_smoke(camp: Vector3) -> void:
	var smoke := Smoke.new()
	smoke.position = camp
	add_child(smoke)


## The next raid won't start gathering for at least this long. One on its way still comes.
func hold_off(seconds: float) -> void:
	if phase == Phase.FIGHT:
		return
	phase = Phase.CALM
	clock = maxf(clock, seconds)
	_clear_smoke()


func _clear_smoke() -> void:
	for child in get_children():
		if child is Smoke:
			child.disperse()


## Back to how it was in a saved game.
func recall(data: Dictionary) -> void:
	phase = data.phase
	number = data.number
	clock = data.clock
	camps.assign(data.camps)
	if phase == Phase.GATHERING:
		for camp in camps:
			_add_smoke(camp)


func _attack() -> void:
	phase = Phase.FIGHT
	_clear_smoke()
	for i in strength():
		@warning_ignore("integer_division")
		var ring := i / camps.size()
		var angle := TAU * ring / 6.0
		var raider := spawn(camps[i % camps.size()] + Vector3(cos(angle), 0, sin(angle)) * (2.0 + 1.6 * floorf(ring / 6.0)))
		raider.toughen(number - 1 + LATE_TOUGHNESS * maxi(0, number - LATE_FROM))


## The open sides of home nearest to any red fire.
func _pick_camps(count: int) -> Array[Vector3]:
	var result := world.plan.camps.duplicate()
	result.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _exposure(a) < _exposure(b))
	return result.slice(0, count)


func _exposure(camp: Vector3) -> float:
	var fire := site.nearest_red_fire(camp)
	return camp.distance_to(fire.global_position) if fire else 0.0
