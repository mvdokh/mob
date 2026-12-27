class_name WorldPlan
extends RefCounted
## One generated land as plain data: heights, biomes, sites, roads and raider camps.
## The same seed always gives the same land. World turns it into something you can walk on.
##
## Home is always at (0, 0, 0), on flat ground. The island is shifted to fit around it.

enum Biome { PLAINS, FOREST, HIGHLANDS, MARSH }

const BIOME_NAMES: Array[String] = ["plains", "forest", "highlands", "marsh"]
const CELL := 4.0                  ## Meters between grid points.
const SIDE := 129                  ## Grid points per side: 512 m across.
const ISLAND_RADIUS := 225.0
const MAX_SLOPE := 0.8             ## Steepest walkable rise over run, about 39 degrees.
const MAX_GRADE := 0.58            ## The same between two grid points, for quick estimates.
const SHORE := 0.4                 ## Ground must be this far above the sea to walk on.
const HOME_FLAT := 21.0
const HOME_BLEND := 16.0
const OUTPOSTS := 11               ## Including the one the rival takes as its home.
const OUTPOST_SPACING := 58.0
const CAMP_DISTANCE := 85.0
const CAMP_SECTORS := 8
const RIVAL_DISTANCE := 115.0      ## The rival lives at least this far away,
const RIVAL_WALK := 230.0          ## and as close as possible to this far on foot.
const HUTS := 8
const MAX_ATTEMPTS := 30

var land_seed := 0
var attempt := 0                   ## How many unfair lands were thrown away first.
var side := SIDE
var origin := Vector2.ZERO         ## World x and z of the grid's first corner.
var sea_level := -1000.0
var heights := PackedFloat32Array()
var biomes := PackedByteArray()
var roads := PackedByteArray()
var steps := PackedInt32Array()    ## Grid steps on foot from home, or -1 if unreachable.
var stations: Array[Dictionary] = []   ## kind, name, at, built
var outposts: Array[Dictionary] = []   ## at, biome
var rival := Vector3.ZERO              ## Where the red camp is.
var huts: Array[Vector3] = []          ## Room for your village to grow.
var camps: Array[Vector3] = []         ## Where raids can gather: one per open side of home.
var trees := PackedVector3Array()
var rocks := PackedVector3Array()
var blocks: Array[Array] = []          ## x, z, width, height, depth. Only on the flat test map.

var _rng := RandomNumberGenerator.new()


static func generate(from_seed: int) -> WorldPlan:
	var plan: WorldPlan
	for i in MAX_ATTEMPTS:
		plan = WorldPlan.new()
		plan.land_seed = from_seed
		plan.attempt = i
		plan._build(hash([from_seed, i]))
		if plan.problems().is_empty():
			return plan
	push_warning("Seed %d never gave a fair land: %s" % [from_seed, plan.problems()])
	return plan


## The flat gray map from steps 1 and 2. Tests of orders and fighting use it, because
## they need to know exactly where everything is.
static func flat() -> WorldPlan:
	var plan := WorldPlan.new()
	plan.side = 31
	plan.origin = Vector2(-60, -60)
	plan.heights.resize(plan.side * plan.side)
	plan.biomes.resize(plan.side * plan.side)
	plan.roads.resize(plan.side * plan.side)
	plan.blocks = [
		[-14.0, -18.0, 10.0, 3.0, 2.0], [12.0, -22.0, 4.0, 9.0, 4.0],
		[24.0, -4.0, 2.0, 3.0, 14.0], [-26.0, 6.0, 6.0, 1.2, 6.0],
		[-6.0, 24.0, 14.0, 3.0, 2.0], [18.0, 26.0, 5.0, 5.0, 5.0],
		[-38.0, -36.0, 7.0, 14.0, 7.0], [40.0, -40.0, 12.0, 4.0, 4.0],
	]
	plan._add_station("beacon", "Beacon", Vector2(0, 0), true)
	plan._add_station("farm", "Farm", Vector2(10, 5), true)
	plan._add_station("farm", "Farm2", Vector2(-11, 6), false)
	plan._add_station("armory", "Armory", Vector2(-7, -5), true)
	plan._add_station("tower", "TowerNorth", Vector2(1, -14), false)
	plan._add_station("tower", "TowerEast", Vector2(15, -3), false)
	plan._add_station("tower", "TowerSouth", Vector2(2, 16), false)
	plan._add_station("tower", "TowerWest", Vector2(-16, -1), false)
	for i in CAMP_SECTORS:
		var angle := TAU * i / CAMP_SECTORS
		plan.camps.append(Vector3(sin(angle), 0, cos(angle)) * 50.0)
	plan.rival = Vector3(-48, 0, 46)
	return plan


## Why this land would be unfair to play. Empty means it's good.
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if stations.is_empty():
		found.append("nowhere flat enough for a home")
		return found
	if camps.size() < 3:
		found.append("only %d open sides" % camps.size())
	if rival == Vector3.ZERO:
		found.append("nowhere for a rival")
	if outposts.size() < 6:
		found.append("only %d sites" % outposts.size())
	for biome: int in [Biome.PLAINS, Biome.FOREST]:
		if not outposts.any(func(o: Dictionary) -> bool: return o.biome == biome and _flat_length(o.at) < 170.0):
			found.append("no %s site within reach" % BIOME_NAMES[biome])
	if not outposts.any(func(o: Dictionary) -> bool: return _flat_length(o.at) < 100.0):
		found.append("no site close to home")
	return found


# --- Reading the land ---

func height_at(x: float, z: float) -> float:
	var gx := clampf((x - origin.x) / CELL, 0.0, side - 1.001)
	var gz := clampf((z - origin.y) / CELL, 0.0, side - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var u := gx - ix
	var v := gz - iz
	var b := heights[iz * side + ix + 1]
	var c := heights[(iz + 1) * side + ix]
	# Matches how the ground mesh splits each square into two triangles.
	if u + v <= 1.0:
		var a := heights[iz * side + ix]
		return a + u * (b - a) + v * (c - a)
	var d := heights[(iz + 1) * side + ix + 1]
	return d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)


func biome_at(x: float, z: float) -> Biome:
	return biomes[_nearest(x, z)] as Biome


## True if you can walk home from there without a long way round.
func is_direct(at: Vector3) -> bool:
	var i := _nearest(at.x, at.z)
	return steps[i] > 0 and steps[i] < maxf(absf(at.x), absf(at.z)) / CELL * 1.3 + 2.0


func road_at(x: float, z: float) -> bool:
	return roads[_nearest(x, z)] == 1


func point(index: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(origin.x + (index % side) * CELL, heights[index], origin.y + (index / side) * CELL)


func home_biome() -> Biome:
	return biome_at(0, 0)


func _nearest(x: float, z: float) -> int:
	var ix := clampi(roundi((x - origin.x) / CELL), 0, side - 1)
	var iz := clampi(roundi((z - origin.y) / CELL), 0, side - 1)
	return iz * side + ix


# --- Building it ---

func _build(noise_seed: int) -> void:
	_rng.seed = noise_seed
	_raise_land(noise_seed)
	if not _settle_home():
		return
	_flatten(Vector3.ZERO, HOME_FLAT, HOME_BLEND)
	_walk_from_home()
	_place_outposts()
	_walk_from_home()  # Leveling the sites can open or close routes.
	outposts = outposts.filter(func(o: Dictionary) -> bool: return steps[_nearest(o.at.x, o.at.z)] > 0)
	if rival and steps[_nearest(rival.x, rival.z)] <= 0:
		rival = Vector3.ZERO
	_find_camps()
	_lay_roads()
	_lay_out_home()
	_scatter()


func _raise_land(noise_seed: int) -> void:
	var rolling := _noise(noise_seed, 0.008, 3)
	var plateau := _noise(noise_seed + 1, 0.0065, 2)
	var slope := _noise(noise_seed + 2, 0.018, 1)
	var wet := _noise(noise_seed + 3, 0.0075, 2)
	var woods := _noise(noise_seed + 4, 0.011, 2)
	var coast := _noise(noise_seed + 5, 0.011, 2)
	sea_level = 0.0
	heights.resize(side * side)
	biomes.resize(side * side)
	roads.resize(side * side)
	var half := (side - 1) / 2.0
	for iz in side:
		for ix in side:
			var x := (ix - half) * CELL
			var z := (iz - half) * CELL
			var r := rolling.get_noise_2d(x, z)
			var height := 5.0 + r * 11.0
			# Highlands rise as plateaus. Their edges are cliffs in some places and ramps
			# in others, which is what makes chokepoints.
			var width := lerpf(0.04, 0.4, smoothstep(0.0, 0.45, slope.get_noise_2d(x, z)))
			var lift := smoothstep(0.1, 0.1 + width, plateau.get_noise_2d(x, z))
			height += lift * 15.0
			var bog := smoothstep(0.12, 0.3, wet.get_noise_2d(x, z)) * (1.0 - lift)
			height = lerpf(height, 1.3 + r * 2.5, bog * 0.85)
			var edge := Vector2(x, z).length() / ISLAND_RADIUS + coast.get_noise_2d(x, z) * 0.22
			var land := 1.0 - smoothstep(0.74, 1.0, edge)
			var i := iz * side + ix
			heights[i] = lerpf(-9.0, height, land)
			if lift > 0.55:
				biomes[i] = Biome.HIGHLANDS
			elif bog > 0.5:
				biomes[i] = Biome.MARSH
			elif woods.get_noise_2d(x, z) > 0.03:
				biomes[i] = Biome.FOREST
			else:
				biomes[i] = Biome.PLAINS


## Picks a fairly level spot, then shifts everything so it's the origin. Each land aims
## for its own number of open sides, so some homes are easy to guard and some aren't.
func _settle_home() -> bool:
	origin = Vector2.ONE * -(side - 1) / 2.0 * CELL
	var reach := int(ISLAND_RADIUS * 0.66 / CELL)
	@warning_ignore("integer_division")
	var middle := (side - 1) / 2
	var wanted_sides := _rng.randi_range(3, 7)
	var best := -1
	var best_miss := INF
	for attempt_index in 160:
		var ix := middle + _rng.randi_range(-reach, reach)
		var iz := middle + _rng.randi_range(-reach, reach)
		var i := iz * side + ix
		var at := point(i)
		if biomes[i] == Biome.MARSH or _relief(at, 28.0) > 7.0 or _lowest(at, 28.0) < SHORE + 0.4:
			continue
		var miss := absf(_open_sides(at) - wanted_sides)
		if miss < best_miss:
			best = i
			best_miss = miss
	if best == -1:
		return false
	var home := point(best)
	origin -= Vector2(home.x, home.z)
	sea_level = -home.y
	for n in heights.size():
		heights[n] -= home.y
	# The whole settlement shares one biome, so its rules are clear.
	_paint(Vector3.ZERO, HOME_FLAT + 4.0, biomes[best])
	return true


## Roughly how many of the eight directions can be walked straight in from.
func _open_sides(at: Vector3) -> int:
	var open := 0
	for sector in CAMP_SECTORS:
		var direction := Vector3(sin(TAU * sector / CAMP_SECTORS), 0, cos(TAU * sector / CAMP_SECTORS))
		var last := at.y
		var clear := true
		for distance in range(28, int(CAMP_DISTANCE), int(CELL)):
			var height := heights[_nearest(at.x + direction.x * distance, at.z + direction.z * distance)]
			if height < SHORE or (distance > 28 and absf(height - last) / CELL > MAX_GRADE):
				clear = false
				break
			last = height
		open += 1 if clear else 0
	return open


func _place_outposts() -> void:
	var candidates: Array[int] = []
	for i in heights.size():
		if steps[i] > 0:
			candidates.append(i)
	_shuffle(candidates)
	# One of each kind within a reasonable walk first, then whatever fits.
	for biome: int in [Biome.PLAINS, Biome.FOREST, Biome.HIGHLANDS, Biome.MARSH]:
		_place_first(candidates, biome, 150.0)
	while outposts.size() < OUTPOSTS and _place_first(candidates, -1, INF):
		pass
	_place_rival()
	for o in outposts:
		_flatten(o.at, 6.0, 9.0)
		_paint(o.at, 8.0, o.biome)


## The rival settles far enough away to leave you alone at first, but not so far that
## marching there takes minutes.
func _place_rival() -> void:
	var best := {}
	var closest := INF
	for o in outposts:
		var off := absf(steps[_nearest(o.at.x, o.at.z)] * CELL - RIVAL_WALK)
		if off < closest and _flat_length(o.at) > RIVAL_DISTANCE:
			best = o
			closest = off
	if best:
		outposts.erase(best)
		rival = best.at
		_flatten(rival, 11.0, 12.0)


func _place_first(candidates: Array[int], biome: int, max_distance: float) -> bool:
	for i in candidates:
		if biome != -1 and biomes[i] != biome:
			continue
		var at := point(i)
		var distance := _flat_length(at)
		if distance < 62.0 or distance > max_distance:
			continue
		if outposts.any(func(o: Dictionary) -> bool: return _flat_length(o.at - at) < OUTPOST_SPACING):
			continue
		if _relief(at, 10.0) > 3.5 or _lowest(at, 10.0) < sea_level + SHORE:
			continue
		outposts.append({"at": at, "biome": biomes[i]})
		return true
	return false


## One gathering place per side of home, as long as raiders can walk in from there.
## A side closed off by cliffs or water is a side you never have to guard.
func _find_camps() -> void:
	for sector in CAMP_SECTORS:
		var best := Vector3.INF
		var best_score := INF
		for radius: float in [70.0, 75.0, 80.0, 85.0, 90.0, 95.0, 100.0]:
			for turn: float in [-0.25, -0.12, 0.0, 0.12, 0.25]:
				var angle := TAU * sector / CAMP_SECTORS + turn
				var i := _nearest(sin(angle) * radius, cos(angle) * radius)
				var at := point(i)
				# Compare with the steps an open field would take, so a long way round doesn't count.
				var direct := maxf(absf(at.x), absf(at.z)) / CELL
				if steps[i] < 0 or steps[i] > direct * 1.2 + 1.0 or _relief(at, 5.0) > 2.5:
					continue
				if outposts.any(func(o: Dictionary) -> bool: return _flat_length(o.at - at) < 16.0) or _flat_length(rival - at) < 22.0:
					continue
				var score := absf(radius - CAMP_DISTANCE) + absf(turn) * 30.0
				if score < best_score:
					best = at
					best_score = score
		if best_score < INF:
			camps.append(best)


## Joins every site to home by the easiest route. New roads reuse old ones where they can.
func _lay_roads() -> void:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, side, side)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for i in heights.size():
		@warning_ignore("integer_division")
		var id := Vector2i(i % side, i / side)
		if steps[i] < 0:
			grid.set_point_solid(id)
		else:
			var weight := 1.0 + _relief(point(i), CELL) * 1.5
			grid.set_point_weight_scale(id, weight + (2.0 if biomes[i] == Biome.MARSH else 0.0))
	var near_first := outposts.duplicate()
	near_first.append({"at": rival})
	near_first.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _flat_length(a.at) < _flat_length(b.at))
	for o in near_first:
		for id in grid.get_id_path(_grid_id(o.at), _grid_id(Vector3.ZERO), true):
			roads[id.y * side + id.x] = 1
			grid.set_point_weight_scale(id, 0.4)


## Places the settlement's stations around the beacon. Positions vary, so which side is
## well covered varies too. Plains have room for a third farm.
func _lay_out_home() -> void:
	_add_station("beacon", "Beacon", Vector2.ZERO, true)
	# x, z and radius of everything placed, starting with the beacon and where you start.
	var taken: Array[Vector3] = [Vector3(0, 0, 2.5), Vector3(0, 7, 5.0)]
	var first := _rng.randf() * TAU
	for i in 4:
		var angle := first + TAU * i / 4.0 + _rng.randf_range(-0.3, 0.3)
		var at := Vector2(sin(angle), cos(angle)) * 16.0
		_add_station("tower", "Tower%d" % (i + 1), at, false)
		taken.append(Vector3(at.x, at.y, 2.2))
	_place_near_home("armory", "Armory", true, 2.4, 6.5, 10.0, taken)
	_place_near_home("farm", "Farm", true, 4.2, 9.0, 14.0, taken)
	_place_near_home("farm", "Farm2", false, 4.2, 9.0, 15.0, taken)
	if home_biome() == Biome.PLAINS:
		_place_near_home("farm", "Farm3", false, 4.2, 9.0, 16.0, taken)
	for i in 400:
		if huts.size() == HUTS:
			break
		var angle := _rng.randf() * TAU
		var at := Vector2(sin(angle), cos(angle)) * _rng.randf_range(11.0, 20.0)
		if taken.all(func(t: Vector3) -> bool: return Vector2(t.x, t.y).distance_to(at) > t.z + 2.4):
			huts.append(Vector3(at.x, 0, at.y))
			taken.append(Vector3(at.x, at.y, 2.0))


func _place_near_home(kind: String, station_name: String, built: bool, radius: float, near: float, far: float, taken: Array[Vector3]) -> void:
	for i in 300:
		var angle := _rng.randf() * TAU
		var at := Vector2(sin(angle), cos(angle)) * _rng.randf_range(near, far)
		var clear := taken.all(func(t: Vector3) -> bool: return Vector2(t.x, t.y).distance_to(at) > t.z + radius)
		if clear:
			_add_station(kind, station_name, at, built)
			taken.append(Vector3(at.x, at.y, radius))
			return


func _add_station(kind: String, station_name: String, at: Vector2, built: bool) -> void:
	stations.append({"kind": kind, "name": station_name, "at": Vector3(at.x, 0, at.y), "built": built})


func _scatter() -> void:
	const TREE_CHANCE := [0.03, 0.72, 0.03, 0.10]
	const ROCK_CHANCE := [0.01, 0.01, 0.10, 0.0]
	const GAP := 5.5
	var across := int((side - 1) * CELL / GAP)
	for gz in across:
		for gx in across:
			var x := origin.x + (gx + 0.5) * GAP + _rng.randf_range(-1.3, 1.3)
			var z := origin.y + (gz + 0.5) * GAP + _rng.randf_range(-1.3, 1.3)
			var roll := _rng.randf()
			var i := _nearest(x, z)
			if heights[i] < sea_level + 1.0 or roads[i] == 1 or Vector2(x, z).length() < HOME_FLAT + 3.0:
				continue
			if _is_narrow(i):
				continue
			var at := Vector3(x, height_at(x, z), z)
			if _is_near(outposts.map(func(o: Dictionary) -> Vector3: return o.at), at, 9.0) or _is_near(camps, at, 6.0) or _is_near([rival], at, 14.0):
				continue
			if roll < TREE_CHANCE[biomes[i]]:
				trees.append(at)
			elif roll > 1.0 - ROCK_CHANCE[biomes[i]]:
				rocks.append(at)


## Part of a route, but with blocked ground right beside it. A tree here could plug it.
func _is_narrow(i: int) -> bool:
	if steps[i] < 0:
		return false
	for n: int in [i - 1, i + 1, i - side, i + side, i - side - 1, i - side + 1, i + side - 1, i + side + 1]:
		if steps[n] < 0:
			return true
	return false


# --- Helpers ---

func _noise(noise_seed: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed & 0x7fffffff
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


## Spreads out from home over ground people can walk, counting steps. A grid point only
## counts if all the ground around it is walkable, so every route is several meters wide.
func _walk_from_home() -> void:
	var open := _open_points()
	steps.resize(heights.size())
	steps.fill(-1)
	var start := _nearest(0, 0)
	steps[start] = 0
	var queue := PackedInt32Array([start])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for dz: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				var n := i + dz * side + dx
				if open[n] == 0 or steps[n] != -1:
					continue
				# No squeezing diagonally between two blocked points.
				if dx != 0 and dz != 0 and (open[i + dx] == 0 or open[i + dz * side] == 0):
					continue
				steps[n] = steps[i] + 1
				queue.append(n)


## 1 for each grid point whose four surrounding squares are dry and not too steep. The
## outermost points are always 0, so neighbors never fall off the grid.
func _open_points() -> PackedByteArray:
	var good := PackedByteArray()
	good.resize(heights.size())
	var lowest := sea_level + SHORE
	for iz in side - 1:
		for ix in side - 1:
			var i := iz * side + ix
			var a := heights[i]
			var b := heights[i + 1]
			var c := heights[i + side]
			var d := heights[i + side + 1]
			var steepest := maxf(Vector2(b - a, c - a).length(), Vector2(d - c, d - b).length()) / CELL
			if steepest <= MAX_SLOPE and minf(minf(a, b), minf(c, d)) >= lowest:
				good[i] = 1
	var open := PackedByteArray()
	open.resize(heights.size())
	for iz in range(1, side - 1):
		for ix in range(1, side - 1):
			var i := iz * side + ix
			open[i] = good[i] & good[i - 1] & good[i - side] & good[i - side - 1]
	return open


func _each_within(at: Vector3, radius: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var span := ceili(radius / CELL)
	var center := _grid_id(at)
	for iz in range(maxi(0, center.y - span), mini(side, center.y + span + 1)):
		for ix in range(maxi(0, center.x - span), mini(side, center.x + span + 1)):
			var i := iz * side + ix
			if _flat_length(point(i) - at) <= radius:
				found.append(i)
	return found


## Difference between the highest and lowest ground within `radius`.
func _relief(at: Vector3, radius: float) -> float:
	var low := INF
	var high := -INF
	for i in _each_within(at, radius):
		low = minf(low, heights[i])
		high = maxf(high, heights[i])
	return high - low


func _lowest(at: Vector3, radius: float) -> float:
	var low := INF
	for i in _each_within(at, radius):
		low = minf(low, heights[i])
	return low


func _flatten(at: Vector3, radius: float, blend: float) -> void:
	for i in _each_within(at, radius + blend):
		var distance := _flat_length(point(i) - at)
		heights[i] = lerpf(at.y, heights[i], smoothstep(radius + CELL, radius + blend, distance))


func _paint(at: Vector3, radius: float, biome: int) -> void:
	for i in _each_within(at, radius):
		biomes[i] = biome


func _grid_id(at: Vector3) -> Vector2i:
	var i := _nearest(at.x, at.z)
	@warning_ignore("integer_division")
	return Vector2i(i % side, i / side)


func _is_near(places: Array, at: Vector3, radius: float) -> bool:
	return places.any(func(p: Vector3) -> bool: return _flat_length(p - at) < radius)


func _shuffle(list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := list[i]
		list[i] = list[j]
		list[j] = swap


func _flat_length(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
