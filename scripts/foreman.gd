class_name Foreman
extends Node
## Keeps everyone busy who isn't following one of your orders. The unarmed run from
## danger, mend your fire, build, farm and fetch wood. Half of your people take up spears,
## stand where the next attack is headed, come to your side when you fight, and pull back
## to the fire when badly hurt. They search old houses for whatever everyone can use.
## When the village is full and supplies pile up, they light the next fire by themselves.
## Only you add people.

const INTERVAL := 0.5
const FIGHTER_SHARE := 0.5
const DANGER := 11.0               ## The unarmed run from raiders this close.
const SAFE := 17.0
const BADLY_HURT := 5
const HEALED := 12
const DEFEND_RANGE := 230.0        ## How far from home fighters go to save a fire.
const PEOPLE_PER_TOWER := 8
const GUARD_DISTANCE := 8.0
const PATROL_DISTANCE := 10.0
const SEARCH_RANGE := 130.0        ## How far from your fires people go to search a house.
const QUIET := 40.0                ## They stay this far from raiders and red fires when they do.
const SEARCHERS := 2
const SPARE := 15                  ## Supplies beyond the price before they light a fire themselves.
const LIGHT_TIME := 6.0            ## Between those fires.
const LIGHT_PEOPLE := 14           ## They do it from this many people on,
const LIGHT_RANGE := 150.0         ## up to this far from a fire you have.
const BACKUP_RANGE := 40.0         ## Free fighters this close come to help you, or go after a thief.
const CHASERS := 2
const BACKUP_REACH := 26.0         ## They go for raiders this close to you.

@export var squad: Squad
@export var site: Site
@export var raids: Raids
@export var world: World
@export var guide: Guide
@export var you: Player

var enabled := true
var _light_wait := LIGHT_TIME
var _clock := 0.0
var _now := 0.0


func _physics_process(delta: float) -> void:
	if not enabled or not world.is_mapped():
		return
	_now += delta
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = INTERVAL
	var raiders := get_tree().get_nodes_in_group(&"raiders")
	_hand_out_rifles()
	_defend(raiders)
	_chase_thieves(raiders)
	_back_you_up(raiders)
	if not _last_stand(raiders):
		_flee(raiders)
		_share_out_work(raiders)
		_light_fires()


# --- Staying alive ---

func _flee(raiders: Array[Node]) -> void:
	for w in squad.workers:
		if not w.auto or w.perched:
			continue
		var fleeing := w.gait == Worker.Gait.FLEE
		if w.armed:
			var recovering := fleeing or w.order == Worker.Order.HOLD and _is_resting(w)
			if w.health <= BADLY_HURT and not recovering and _nearest(raiders, w.global_position, SAFE):
				_run_home(w, raiders)
			continue
		var threat := _nearest(raiders, w.global_position, SAFE if fleeing else DANGER)
		if threat and (not fleeing or w.distance_to_target() < 2.0):
			_run_home(w, raiders)


func _is_resting(w: Worker) -> bool:
	return w.health < HEALED and w.global_position.distance_to(site.beacon.global_position) < Squad.WARMTH


## When raiders reach your fire and too few fighters are home, everyone nearby pitches in.
func _last_stand(raiders: Array[Node]) -> bool:
	var home := site.beacon.global_position
	var attackers := raiders.filter(func(r) -> bool: return r.global_position.distance_to(home) < 9.0)
	if attackers.is_empty():
		return false
	var defenders := squad.fighters().filter(func(w) -> bool: return w.global_position.distance_to(home) < 30.0)
	var helpers := squad.workers.filter(func(w) -> bool:
		return w.auto and not w.armed and not w.perched and w.global_position.distance_to(home) < 60.0)
	if defenders.size() * 2 >= attackers.size() or helpers.size() + defenders.size() * 2 <= attackers.size():
		return false
	for w: Worker in helpers:
		if w.order != Worker.Order.ATTACK:
			w.attack(_nearest(attackers, w.global_position, INF))
	return true


## To the side of your fire that's away from the nearest raider, or straight away from
## them if they're already there.
func _run_home(w: Worker, raiders: Array[Node]) -> void:
	var threat := _nearest(raiders, w.global_position, INF)
	var home := site.beacon.global_position
	var away := home - threat.global_position
	away.y = 0
	var from := home
	var goal := home + away.normalized() * 6.0
	if away.length() < 14.0:
		var apart := w.global_position - threat.global_position
		apart.y = 0
		from = w.global_position
		goal = from + apart.normalized() * 14.0
	w.go_to(world.walkable_near(from, goal), null, Worker.Gait.FLEE)


func _nearest(raiders: Array[Node], to: Vector3, within: float) -> Raider:
	var best: Raider = null
	for r: Raider in raiders:
		var distance := r.global_position.distance_to(to)
		if distance < within:
			best = r
			within = distance
	return best


# --- Defending ---

## Fighters line up between a threatened fire and whoever is coming for it, and spread
## out when there's more than one. With nothing to fear, they patrol around home.
func _defend(raiders: Array[Node]) -> void:
	if raids.phase == Raids.Phase.FIGHT:
		for w in squad.workers:
			if w.is_lingering():
				w.dismiss()  # Nothing left to do out there, and they're needed at home.
	var guards: Array[Worker] = squad.workers.filter(func(w) -> bool:
		return w.auto and w.armed and w.gait != Worker.Gait.FLEE and not _is_resting(w))
	if guards.is_empty():
		return
	var posts := _threatened_spots(raiders)
	if posts.is_empty():
		for w in guards:
			if not w.foe:
				_stroll(w, PATROL_DISTANCE)
		return
	for i in posts.size():
		var group: Array[Worker] = []
		for j in guards.size():
			if j % posts.size() == i and not guards[j].foe:
				group.append(guards[j])
		# Only move people when their post has really shifted.
		var late := group.any(func(w) -> bool: return w.target.distance_to(posts[i]) > 7.0)
		if late:
			var assigned := squad.match_nearest(group, squad.spots_around(posts[i], group.size()))
			for w: Worker in assigned:
				w.go_to(assigned[w])


## Whoever isn't busy comes to help when you're in a fight.
func _back_you_up(raiders: Array[Node]) -> void:
	if not you.is_fighting():
		return
	var foe := _nearest(raiders, you.global_position, BACKUP_REACH)
	if not foe:
		return
	for w in squad.workers:
		if w.auto and w.armed and not w.perched and not w.foe and w.order != Worker.Order.ATTACK and w.gait != Worker.Gait.FLEE \
				and w.health > BADLY_HURT and w.global_position.distance_to(you.global_position) < BACKUP_RANGE:
			w.attack(foe)


## Found rifles go to whoever has a spear and is close to home.
func _hand_out_rifles() -> void:
	if site.rifles <= 0:
		return
	for w in squad.fighters():
		if site.rifles > 0 and not w.has_rifle and not w.perched and w.global_position.distance_to(site.beacon.global_position) < 40.0:
			site.rifles -= 1
			w.take_rifle()


func _threatened_spots(raiders: Array[Node]) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if raids.phase == Raids.Phase.GATHERING:
		for camp in raids.camps:
			_add_post(spots, site.nearest_fire(camp), camp)
	var closest: Dictionary[Beacon, Raider] = {}
	for r: Raider in raiders:
		if not r.is_attacking() or not r.beacon or r.stray:
			continue
		var fire := r.beacon
		if not closest.has(fire) or _gap(r, fire) < _gap(closest[fire], fire):
			closest[fire] = r
	for fire in closest:
		_add_post(spots, fire, closest[fire].global_position)
	return spots


## A couple of fighters go after anyone who runs off with your supplies.
func _chase_thieves(raiders: Array[Node]) -> void:
	for thief: Raider in raiders:
		if thief.stolen == 0:
			continue
		var chasers := squad.workers.filter(func(w) -> bool: return w.foe == thief).size()
		for w in squad.fighters():
			if chasers >= CHASERS:
				break
			if w.auto and not w.perched and not w.foe and w.gait != Worker.Gait.FLEE and w.health > BADLY_HURT \
					and w.global_position.distance_to(thief.global_position) < BACKUP_RANGE:
				w.attack(thief)
				chasers += 1


func _add_post(spots: Array[Vector3], fire: Beacon, from: Vector3) -> void:
	var at := fire.global_position
	if at.distance_to(site.beacon.global_position) > DEFEND_RANGE:
		return
	var toward := from - at
	toward.y = 0
	var spot := at + toward.normalized() * minf(GUARD_DISTANCE, toward.length())
	if spots.all(func(other: Vector3) -> bool: return other.distance_to(spot) > 6.0):
		spots.append(spot)


func _gap(r: Raider, fire: Beacon) -> float:
	return r.global_position.distance_to(fire.global_position)


## A slow walk to somewhere near your fire, now and then.
func _stroll(w: Worker, distance: float) -> void:
	var out := w.global_position.distance_to(site.beacon.global_position)
	if out < distance + 8.0 and _now < w.next_stroll:
		return
	if w.order == Worker.Order.GO and out > distance + 8.0 and w.target.distance_to(site.beacon.global_position) < distance + 8.0:
		return  # Already on the way back.
	w.next_stroll = _now + randf_range(9.0, 22.0)
	var angle := randf() * TAU
	var home := site.beacon.global_position
	var spot := world.walkable_near(home, home + Vector3(sin(angle), 0, cos(angle)) * distance * randf_range(0.85, 1.15))
	w.go_to(spot, null, Worker.Gait.STROLL if out < distance + 8.0 else Worker.Gait.RUN)


# --- Working ---

func _share_out_work(raiders: Array[Node]) -> void:
	var people := squad.workers.size()
	var home := site.beacon
	if home.health < home.full_health and home.crew.size() < 2 and not _nearest(raiders, home.global_position, 15.0):
		_assign(home, true)

	var armory: Armory = site.get_node("Armory")
	var armed := squad.fighters().size() + armory.crew.size()
	if armed < floori(people * FIGHTER_SHARE) and armory.free_slots() > 0:
		_assign(armory, true)

	var farms := site.get_children().filter(func(s) -> bool: return s is Farm)
	var towers := site.get_children().filter(func(s) -> bool: return s is Watchtower)
	for farm: Farm in farms:
		if not farm.built and farm.crew.is_empty():
			_assign(farm, false)
			break  # One at a time.
	var wanted_towers := floori(float(people) / PEOPLE_PER_TOWER)
	for tower: Watchtower in towers:
		if wanted_towers <= 0:
			break
		wanted_towers -= 1
		if tower.crew.is_empty() and (tower.built or site.supplies >= tower.price() + _set_aside()):
			_assign(tower, true)
			break
	for farm: Farm in farms:
		if farm.built and farm.free_slots() > 0:
			_assign(farm, false)
			break

	_send_searchers(raiders)

	for w in _hands(false):
		if w.order == Worker.Order.GATHER or w.station:
			continue
		var spot := _free_gather_spot(raiders)
		if spot != Vector3.INF:
			w.gather(spot)
		else:
			_stroll(w, 5.0)


## A couple of people look through the nearest houses for things everyone can use.
func _send_searchers(raiders: Array[Node]) -> void:
	if raids.phase == Raids.Phase.FIGHT or squad.workers.size() < 8:
		return
	var out := site.buildings.filter(func(b) -> bool: return not b.crew.is_empty()).size()
	if out >= SEARCHERS:
		return
	var best: Building = null
	for house in site.buildings:
		var distance := house.global_position.length()
		if not house.has_goods() or not house.crew.is_empty() or site.from_yours(house.global_position) > SEARCH_RANGE or best and best.global_position.length() < distance:
			continue
		if not site.nearest_red_fire(house.global_position, QUIET) and not _nearest(raiders, house.global_position, QUIET):
			best = house
	if best:
		_assign(best, true)
		best.known = true


## Makes room for more people once every place is taken. Until then the supplies are yours to
## add people with, which nobody does for you.
func _light_fires() -> void:
	_light_wait -= INTERVAL
	var people := squad.workers.size()
	if _light_wait > 0.0 or people < site.room() or people < LIGHT_PEOPLE or raids.phase != Raids.Phase.CALM:
		return
	var fire := guide.next_cold_fire()
	if fire and site.from_yours(fire.global_position) < LIGHT_RANGE and site.supplies >= fire.price() + SPARE:
		_assign(fire, true)
		_light_wait = LIGHT_TIME


## Supplies left alone, so that you can always afford your own next step.
func _set_aside() -> int:
	if squad.workers.size() < site.room():
		return site.person_price()
	return Outpost.LIGHT_COST


## People with nothing better to do: idle ones and gatherers, and farmers if allowed.
func _hands(farmers_too: bool) -> Array[Worker]:
	return squad.workers.filter(func(w) -> bool:
		if not w.auto or w.armed or w.perched or w.gait == Worker.Gait.FLEE or w.order == Worker.Order.ATTACK:
			return false
		return not w.station or (farmers_too and w.station is Farm and w.station.built))


func _assign(station: Station, farmers_too: bool) -> void:
	var best: Worker = null
	var best_score := INF
	for w in _hands(farmers_too):
		var score := w.global_position.distance_to(station.global_position)
		if w.station:
			score += 100.0
		if w.is_carrying():
			score += 30.0  # Let them bring it home first, if someone else can go.
		if score < best_score:
			best = w
			best_score = score
	if best:
		station.assign(best)


## The closest tree or rock nobody else is using, away from red fires and raiders.
func _free_gather_spot(raiders: Array[Node]) -> Vector3:
	var taken := squad.workers.filter(func(w) -> bool: return w.order == Worker.Order.GATHER).map(func(w) -> Vector3: return w.gather_spot())
	for spot in site.gather_spots:
		if not spot in taken and not site.nearest_red_fire(spot, 25.0) and not _nearest(raiders, spot, 25.0):
			return spot
	return Vector3.INF
