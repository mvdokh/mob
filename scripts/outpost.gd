class_name Outpost
extends Beacon
## A fire out in the land. It starts cold, and either side can light it. A fire of yours
## sends supplies and houses more people, plus something that depends on its biome. Beat
## out a red one and it's yours. Raiders beat out yours, but only settlers light it red.

signal captured
signal lit                         ## By you, not by taking it.

const FIRE_HEALTH := 40
const LIGHT_COST := 25
const MORE_PER_FIRE := 12           ## Each fire you hold makes the next one dearer.
const TRICKLE_TIME := 8.0
const ALARM_TIME := 6.0
const ROOM := 4                    ## How many people it houses.
const MARGIN := 3                  ## Bring this many more fighters than there are guards.
const ENOUGH := 38                 ## This many can take on anything.
const TITLES: Array[String] = ["Farmstead", "Lumber camp", "Quarry", "Herb garden"]
const PERKS: Array[String] = ["2x supplies", "Cheap building", "Sharp spears", "Fast healing"]
const BANNERS: Array[Color] = [
	Color(0.93, 0.80, 0.35), Color(0.35, 0.62, 0.35), Color(0.62, 0.72, 0.88), Color(0.62, 0.46, 0.72),
]
const RED := Color(0.86, 0.16, 0.14)
const RED_FLAMES: Array[Color] = [Color(0.85, 0.10, 0.16), Color(1.0, 0.42, 0.40)]

var biome := WorldPlan.Biome.PLAINS
var known := false                 ## You've seen it, so it's on your compass.
var red := false                   ## The rival holds it.
var alarm := 0.0                   ## Seconds its guards stay alert after a hit.
var room := ROOM
var asleep := 0                    ## Guards who aren't really there, because nobody is around to see.
var _trickle := 0.0


func _init() -> void:
	cost = LIGHT_COST
	slots = 1
	built = false
	solid = true
	size = Vector3(2.4, 3.0, 2.4)
	full_health = FIRE_HEALTH
	health = FIRE_HEALTH


func _ready() -> void:
	if not title or title == "Station":
		title = TITLES[biome]
	super()


## Where the marker for it floats.
func mark_point() -> Vector3:
	return global_position + Vector3.UP * 4.5


func price() -> int:
	return ceili((cost + MORE_PER_FIRE * site.lit_outposts().size()) * site.build_factor())


func is_burning() -> bool:
	return red or is_lit()


func is_cold() -> bool:
	return not is_burning()


func _build_act() -> Puppet.Act:
	return Puppet.Act.KNEEL


## Anyone can light a fire, with or without a spear.
func accepts(_worker: Worker) -> bool:
	return not red


## You light it yourself. Free if someone you've already paid for is on their way.
func light() -> bool:
	if not is_cold() or not (_paid or site.spend(price())):
		return false
	_complete()
	return true


func guards() -> Array[Raider]:
	var here: Array[Raider] = []
	for r: Raider in get_tree().get_nodes_in_group(&"raiders"):
		if r.duty == Raider.Duty.GUARD and r.claim == self:
			here.append(r)
	return here


func guard_count() -> int:
	return guards().size() + asleep


## How many fighters it takes to beat the guards of a red fire.
func fighters_needed() -> int:
	return mini(guard_count() + MARGIN, ENOUGH)


func take_damage(amount: int) -> void:
	if is_cold():
		return
	alarm = ALARM_TIME
	super(amount)
	if health <= 0:
		if red:
			_change_hands()
		else:
			_go_dark()


## The rival's settlers have lit it.
func turn_red() -> void:
	red = true
	built = false
	_reset()


## Your people beat out the red flame and light their own, free of charge.
func _change_hands() -> void:
	red = false
	built = true
	asleep = 0
	_reset()
	known = true
	captured.emit()


## Its camp was beaten, so nobody keeps it burning.
func go_out() -> void:
	known = true
	_go_dark()


## Back to a cold plot. Whoever was tending it is free again, and it can be relit.
func _go_dark() -> void:
	red = false
	asleep = 0
	built = false
	_reset()


func _reset() -> void:
	for w in crew.duplicate():
		w.dismiss()
	_progress = 0.0
	_trickle = 0.0
	health = full_health
	_rebuild_look()


func _finished() -> void:
	Sounds.play("ignite", global_position + Vector3.UP * 2.0, 0.0, 9.0)
	health = full_health
	_trickle = 0.0
	known = true
	for w in crew.duplicate():
		w.dismiss()
	lit.emit()


func _is_standing() -> bool:
	return is_burning()


func _build_status() -> String:
	if red:
		return "%d guards\nBring %d fighters" % [guard_count(), fighters_needed()]
	if _paid or not is_affordable():
		return super()
	return super() + "\n+%d people, %s" % [room, PERKS[biome].to_lower()]


func _status() -> String:
	return "\n" + PERKS[biome]


func _physics_process(delta: float) -> void:
	super(delta)
	alarm = maxf(0.0, alarm - delta)
	if is_lit():
		_trickle += delta * (2.0 if biome == WorldPlan.Biome.PLAINS else 1.0) / TRICKLE_TIME
		if _trickle >= 1.0:
			_trickle -= 1.0
			site.earn(1)


func _flame_colors() -> Array[Color]:
	return RED_FLAMES if red else FLAMES


## A tall banner, so you can spot it from high ground.
func _model(parent: Node3D) -> void:
	super(parent)
	if is_cold():
		parent.remove_child(_flame)
		_flame.queue_free()
		_flame = null
	var wood := Color(0.36, 0.28, 0.2)
	Shapes.cylinder(parent, 0.08, 0.12, 9.0, Vector3(1.6, 4.5, 0), wood)
	Shapes.banner(parent, Vector3(1.7, 2.6, 0.08), Vector3(2.5, 7.4, 0), RED if red else BANNERS[biome])
	if not is_cold():
		for at: Vector3 in [Vector3(-3.4, 0, 2.6), Vector3(3.4, 0, -2.6)]:
			at.y = site.world.on_ground(global_position + at).y - global_position.y
			Torch.post(parent, at)
