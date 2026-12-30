class_name Kit
extends RefCounted
## Collects many small parts and joins them, so a house made of hundreds of pieces costs no
## more to draw than a few. Parts that look alike, such as everything made of wood, share one
## material and only differ in color.

## Where the next parts go. Turn or move it to build a wall flat and stand it up afterwards.
var place := Transform3D.IDENTITY

var _points: Dictionary[String, PackedVector3Array] = {}
var _normals: Dictionary[String, PackedVector3Array] = {}
var _colors: Dictionary[String, PackedColorArray] = {}
var _corners: Dictionary[String, PackedInt32Array] = {}

## How rough, how metallic and how woven each look is on something worn.
const WORN := {
	"steel": Vector3(0.36, 0.75, 0.0), "iron": Vector3(0.40, 0.70, 0.0), "brass": Vector3(0.34, 0.60, 0.0), "glass": Vector3(0.06, 0.40, 0.0),
	"handle": Vector3(0.62, 0.0, 0.5), "wood": Vector3(0.9, 0.0, 0.6), "leather": Vector3(0.66, 0.0, 0.5), "skin": Vector3(0.72, 0.0, 0.0),
}

static var _shapes: Dictionary[String, Array] = {}
static var _worn: Array[ShaderMaterial] = []
static var _paints: Dictionary[String, StandardMaterial3D] = {}


func box(size: Vector3, at: Vector3, color: Color, turn := Vector3.ZERO, look := "") -> void:
	var angle := Basis.from_euler(turn)
	_put("box", Transform3D(angle * Basis.from_scale(size), at), angle, color, look)


## Upright and round, unless you turn it.
func round_part(top: float, bottom: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO, sides := 8, look := "") -> void:
	var angle := Basis.from_euler(turn)
	_put("round %.3f %.3f %.3f %d" % [top, bottom, height, sides], Transform3D(angle, at), angle, color, look)


## The triangle under a roof. It points up, and is `size.z` thick.
func gable(size: Vector3, at: Vector3, color: Color, look := "") -> void:
	_put("gable %.2f %.2f %.2f" % [size.x, size.y, size.z], Transform3D(Basis.IDENTITY, at), Basis.IDENTITY, color, look)


## A timber from one place to another.
func beam(from: Vector3, to: Vector3, thick: Vector2, color: Color, look := "") -> void:
	var way := (to - from).normalized()
	var angle := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	_put("box", Transform3D(angle * Basis.from_scale(Vector3(thick.x, thick.y, from.distance_to(to))), (from + to) / 2.0), angle, color, look)


## Steps with a rail. `from` and `to` are the middle of the lowest and highest edge.
func stairs(from: Vector3, to: Vector3, width: float, color: Color, rail_side: float, look := "") -> void:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var way := flat.normalized()
	var side := way.cross(Vector3.UP)
	var angle := Vector3(0, atan2(-way.x, -way.z), 0)
	var count := roundi((to.y - from.y) / 0.21)
	var deep := flat.length() / count
	for i in count:
		var at := from + way * (i + 0.5) * deep + Vector3.UP * (to.y - from.y) * (i + 1.0) / count
		if look == "":
			box(Vector3(width, 0.05, deep + 0.05), at + Vector3.DOWN * 0.025, color.lightened(0.04 * (i % 2)), angle)
		else:
			box(Vector3(width, 0.24, deep + 0.02), at + Vector3.DOWN * 0.12, color.darkened(0.05 * (i % 3)), angle, look)
	if look == "":
		for edge: float in [-1.0, 1.0]:
			var out := side * edge * (width / 2.0 - 0.03) + Vector3.DOWN * 0.12
			beam(from + out, to + out, Vector2(0.06, 0.24), color.darkened(0.2))
	if rail_side != 0.0:
		var out := side * rail_side * (width / 2.0 - 0.03)
		beam(from + out + Vector3.UP * 0.95, to + out + Vector3.UP * 0.95, Vector2(0.07, 0.07), color.darkened(0.15))
		for i in 5:
			var foot := from.lerp(to, i / 4.0) + out
			beam(foot, foot + Vector3.UP * 0.95, Vector2(0.06, 0.06), color.darkened(0.15))


## Rails with posts. Leave the ends where you want to pass.
func fence(from: Vector3, to: Vector3, height: float, color: Color) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / 1.2))
	for i in count + 1:
		var foot := from.lerp(to, float(i) / count)
		beam(foot, foot + Vector3.UP * (height + 0.06), Vector2(0.09, 0.09), color.darkened(0.1))
	for share: float in [0.5, 0.95]:
		beam(from + Vector3.UP * height * share, to + Vector3.UP * height * share, Vector2(0.05, 0.10), color)


## Rows of shingles on a slope between two level edges, each `long` along z.
func shingles(eave: Vector2, ridge: Vector2, long: float, rows: int, color: Color, seed_of: int, mossy := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	var slope := ridge - eave
	var tilt := atan2(slope.y, slope.x)
	var deep := slope.length() / rows
	var middle := (eave + ridge) / 2.0
	box(Vector3(slope.length(), 0.08, long - 0.06), Vector3(middle.x, middle.y, 0), color.darkened(0.5), Vector3(0, 0, tilt))
	var up := Vector2(-slope.y, slope.x).normalized() * (1.0 if slope.x > 0.0 else -1.0)
	for row in rows:
		var at := eave + slope * (row + 0.42) / rows + up * 0.075
		var along := -long / 2.0
		while along < long / 2.0 - 0.02:
			var wide := minf(rng.randf_range(0.34, 0.62), long / 2.0 - along)
			var shade := color.darkened(rng.randf_range(0.0, 0.26))
			if rng.randf() < mossy:
				shade = shade.lerp(Color(0.27, 0.34, 0.16), 0.6)
			box(Vector3(deep * 1.22, 0.05, wide - 0.018), Vector3(at.x, at.y, along + wide / 2.0), shade, Vector3(0, 0, tilt - 0.055 * signf(slope.x) + rng.randf_range(-0.012, 0.012)))
			along += wide


func barrel(at: Vector3, color: Color, height := 0.85) -> void:
	round_part(0.31, 0.26, height / 2.0, at + Vector3.UP * height * 0.25, color, Vector3.ZERO, 12)
	round_part(0.26, 0.31, height / 2.0, at + Vector3.UP * height * 0.75, color, Vector3.ZERO, 12)
	for share: float in [0.16, 0.5, 0.84]:
		var wide := 0.32 if share == 0.5 else 0.295
		round_part(wide, wide, 0.045, at + Vector3.UP * height * share, Color(0.20, 0.19, 0.19), Vector3.ZERO, 12)


func crate(at: Vector3, wide: float, turn: float, color: Color) -> void:
	var before := place
	place = place * Transform3D(Basis(Vector3.UP, turn), at)
	box(Vector3.ONE * wide * 0.94, Vector3.UP * wide / 2.0, color.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		for face in 2:
			var out := (Vector3.RIGHT if face == 0 else Vector3.BACK) * side * wide * 0.48
			var across := Vector3.BACK if face == 0 else Vector3.RIGHT
			for edge: float in [0.08, 0.92]:
				beam(out - across * wide / 2.0 + Vector3.UP * wide * edge, out + across * wide / 2.0 + Vector3.UP * wide * edge, Vector2(0.05, 0.11), color)
			beam(out - across * wide * 0.42 + Vector3.UP * wide * 0.1, out + across * wide * 0.42 + Vector3.UP * wide * 0.9, Vector2(0.04, 0.09), color)
	place = before


## Split logs, stacked with the cut ends showing.
func firewood(at: Vector3, long: float, rows: int, along_z := true) -> void:
	var count := int(long / 0.24)
	for row in rows:
		for i in count - row % 2:
			var out := (i + 0.5 + (row % 2) * 0.5) * 0.24 - long / 2.0
			var spot := at + (Vector3(0, 0, out) if along_z else Vector3(out, 0, 0)) + Vector3.UP * (0.12 + row * 0.205)
			var turn := Vector3(0, 0, PI / 2.0) if along_z else Vector3(PI / 2.0, 0, 0)
			round_part(0.115, 0.115, 0.52, spot, Color(0.36, 0.27, 0.18).darkened(0.08 * ((i + row) % 3)), turn, 7)
			round_part(0.095, 0.095, 0.545, spot, Color(0.74, 0.58, 0.38), turn, 7)


# --- Finer shapes, for things you see up close ---

## A box with its edges cut off.
func block(size: Vector3, at: Vector3, color: Color, bevel := 0.004, turn := Vector3.ZERO, look := "") -> void:
	var half := size / 2.0
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.95)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	# Each corner has three points: one on each of the faces that meet there.
	var corner := func(sign_of: Vector3, face: int) -> Vector3:
		var point := sign_of * (half - Vector3.ONE * cut)
		point[face] = sign_of[face] * half[face]
		return point
	for face in 3:
		var u := (face + 1) % 3
		var v := (face + 2) % 3
		for side: float in [-1.0, 1.0]:
			var quad: Array[Vector3] = []
			for step: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var way := Vector3.ZERO
				way[face] = side
				way[u] = step.x
				way[v] = step.y
				quad.append(corner.call(way, face))
			var out := Vector3.ZERO
			out[face] = side
			_flat_face(points, normals, quad, out)
			# The edge between this face and the next one round.
			for other: float in [-1.0, 1.0]:
				var strip: Array[Vector3] = []
				for step: Array in [[-1.0, face], [1.0, face], [1.0, u], [-1.0, u]]:
					var way := Vector3.ZERO
					way[face] = side
					way[u] = other
					way[v] = step[0]
					strip.append(corner.call(way, step[1]))
				var lean := out
				lean[u] = other
				_flat_face(points, normals, strip, lean)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var way := Vector3(x, y, z)
				_flat_face(points, normals, [corner.call(way, 0), corner.call(way, 1), corner.call(way, 2)] as Array[Vector3], way)
	_add_faces(points, normals, Transform3D(Basis.from_euler(turn), at), color, look)


## Something turned on a lathe. The profile goes up along y: how wide it is, at what height.
func turned(profile: Array[Vector2], at: Vector3, color: Color, turn := Vector3.ZERO, sides := 14, look := "", stretch := Vector3.ONE) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var slopes: Array[Vector2] = []
	for i in profile.size() - 1:
		var along := profile[i + 1] - profile[i]
		slopes.append(Vector2(along.y, -along.x).normalized())
	for i in slopes.size():
		var low := slopes[i]
		var high := slopes[i]
		if i > 0 and slopes[i].dot(slopes[i - 1]) > 0.72:  # A gentle bend is smooth, a sharp one is an edge.
			low = (slopes[i] + slopes[i - 1]).normalized()
		if i < slopes.size() - 1 and slopes[i].dot(slopes[i + 1]) > 0.72:
			high = (slopes[i] + slopes[i + 1]).normalized()
		for j in sides:
			var a := TAU * j / sides
			var b := TAU * (j + 1) / sides
			var ring := func(angle: float, level: int, slope: Vector2) -> Array:
				var out := Vector3(cos(angle), 0, sin(angle))
				return [(out * profile[level].x + Vector3.UP * profile[level].y) * stretch, ((out * slope.x + Vector3.UP * slope.y) / stretch).normalized()]
			_smooth_quad(points, normals, ring.call(a, i, low), ring.call(b, i, low), ring.call(b, i + 1, high), ring.call(a, i + 1, high))
	_add_faces(points, normals, Transform3D(Basis.from_euler(turn), at), color, look)


func ball(radius: float, at: Vector3, color: Color, stretch := Vector3.ONE, sides := 12, look := "", turn := Vector3.ZERO) -> void:
	var profile: Array[Vector2] = []
	@warning_ignore("integer_division")
	var rows := maxi(4, sides / 2)
	for i in rows + 1:
		var angle := PI * i / rows - PI / 2.0
		profile.append(Vector2(maxf(cos(angle), 0.0), sin(angle)) * radius)
	turned(profile, at, color, turn, sides, look, stretch)


## A bent, round thing along a path: a handle, a rope, a finger. `wide` is its radius, or one
## for each point. Squash it for straps. `up` says which way the squashed side faces.
func tube(path: Array[Vector3], wide: Variant, color: Color, sides := 8, look := "", squash := Vector2.ONE, up := Vector3.UP) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var rings: Array[Array] = []
	for i in path.size():
		var way := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var lift := up if absf(way.dot(up)) < 0.95 else (Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.BACK)
		var across := way.cross(lift).normalized()
		lift = across.cross(way)
		var radius: float = wide if wide is float else wide[i]
		var ring := []
		for j in sides:
			var angle := TAU * (j + 0.5) / sides
			ring.append([path[i] + (across * cos(angle) * squash.x + lift * sin(angle) * squash.y) * radius,
				(across * cos(angle) / squash.x + lift * sin(angle) / squash.y).normalized()])
		rings.append(ring)
	for i in rings.size() - 1:
		for j in sides:
			var k := (j + 1) % sides
			if sides <= 4:  # Square ones keep their edges.
				var quad: Array[Vector3] = [rings[i][j][0], rings[i][k][0], rings[i + 1][k][0], rings[i + 1][j][0]]
				_flat_face(points, normals, quad, rings[i][j][1] + rings[i][k][1])
			else:
				_smooth_quad(points, normals, rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j])
	for end in 2:
		var last: Array = rings[-end]
		var cap: Array[Vector3] = []
		for spot: Array in last:
			cap.append(spot[0])
		_flat_face(points, normals, cap, (path[0] - path[1]) if end == 0 else (path[-1] - path[-2]))
	_add_faces(points, normals, Transform3D.IDENTITY, color, look)


## The same path with its corners rounded off.
static func smooth(path: Array[Vector3], steps := 4) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for i in path.size() - 1:
		var before := path[maxi(i - 1, 0)]
		var after := path[mini(i + 2, path.size() - 1)]
		for j in steps:
			result.append(path[i].cubic_interpolate(path[i + 1], before, after, j / float(steps)))
	result.append(path[-1])
	return result


## A flat piece cut to an outline, given as z and y, and `thick` along x. With `edges`, each
## point can be thinner: 0 makes it sharp there.
func plate(outline: Array[Vector2], thick: float, at: Vector3, color: Color, turn := Vector3.ZERO, look := "", edges: Array[float] = [], bevel := 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var flat := PackedVector2Array(outline)
	var inner := flat.duplicate()
	if bevel > 0.0:
		var spin := 1.0 if Geometry2D.is_polygon_clockwise(flat) else -1.0
		for i in flat.size():
			var before := (flat[i] - flat[i - 1]).normalized()
			var after := (flat[(i + 1) % flat.size()] - flat[i]).normalized()
			var lean := (before.orthogonal() + after.orthogonal()).normalized() * spin
			inner[i] = flat[i] + lean * bevel / maxf(0.5, absf(lean.dot(before.orthogonal())))
	var place_of := func(i: int, side: float, inside: bool) -> Vector3:
		var share := edges[i] if edges else 1.0
		var spot := inner[i] if inside else flat[i]
		var deep := thick / 2.0 * share
		return Vector3(side * (deep if inside or bevel == 0.0 else maxf(0.0, deep - bevel)), spot.y, spot.x)
	var triangles := Geometry2D.triangulate_polygon(inner)
	for side: float in [-1.0, 1.0]:
		@warning_ignore("integer_division")
		for i in triangles.size() / 3:
			_flat_face(points, normals, [place_of.call(triangles[i * 3], side, true), place_of.call(triangles[i * 3 + 1], side, true), place_of.call(triangles[i * 3 + 2], side, true)] as Array[Vector3], Vector3(side, 0, 0))
	var middle := Vector2.ZERO
	for spot in flat:
		middle += spot / flat.size()
	var clockwise := 1.0 if Geometry2D.is_polygon_clockwise(flat) else -1.0
	for i in flat.size():
		var j := (i + 1) % flat.size()
		var way := (flat[j] - flat[i]).orthogonal() * -clockwise
		var out := Vector3(0, way.y, way.x)
		_flat_face(points, normals, [place_of.call(i, -1.0, false), place_of.call(j, -1.0, false), place_of.call(j, 1.0, false), place_of.call(i, 1.0, false)] as Array[Vector3], out)
		if bevel > 0.0:
			for side: float in [-1.0, 1.0]:
				_flat_face(points, normals, [place_of.call(i, side, false), place_of.call(j, side, false), place_of.call(j, side, true), place_of.call(i, side, true)] as Array[Vector3], out.normalized() + Vector3(side, 0, 0))
	_add_faces(points, normals, Transform3D(Basis.from_euler(turn), at), color, look)


## A blade with a ridge down the middle, along z. Each step is where, how wide and how thick.
func blade(steps: Array[Vector3], at: Vector3, color: Color, turn := Vector3.ZERO, look := "") -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in steps.size() - 1:
		var a := steps[i]
		var b := steps[i + 1]
		for up: float in [-1.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				_flat_face(points, normals, [Vector3(side * a.z / 2.0, 0, a.x), Vector3(0, up * a.y / 2.0, a.x), Vector3(0, up * b.y / 2.0, b.x), Vector3(side * b.z / 2.0, 0, b.x)] as Array[Vector3], Vector3(side, up * 0.2, 0))
	_add_faces(points, normals, Transform3D(Basis.from_euler(turn), at), color, look)


## Rings of cord or leather around a handle that runs along z.
func wrap(from: float, to: float, wide: float, color: Color, count: int, at := Vector3.ZERO, look := "leather") -> void:
	var step := (to - from) / count
	for i in count:
		var z := from + step * (i + 0.5)
		var half := absf(step) * 0.54
		turned([Vector2(wide * 0.90, -half), Vector2(wide * 1.08, -half * 0.4), Vector2(wide * 1.08, half * 0.4), Vector2(wide * 0.90, half)] as Array[Vector2],
			at + Vector3(0, 0, z), color.darkened(0.07 * (i % 2)), Vector3(PI / 2.0, 0, 0), 10, look)


## A round head, sunk into a surface that faces `out`.
func rivet(at: Vector3, out: Vector3, radius: float, color: Color, look := "") -> void:
	var turn := Basis(Quaternion(Vector3.UP, out.normalized())).get_euler()
	turned([Vector2(radius, -radius * 0.2), Vector2(radius, radius * 0.15), Vector2(radius * 0.72, radius * 0.5), Vector2(0, radius * 0.66)] as Array[Vector2], at, color, turn, 7, look)


## Triangles that all face `out`. The order of the corners doesn't matter.
static func _flat_face(points: PackedVector3Array, normals: PackedVector3Array, corners: Array[Vector3], out: Vector3) -> void:
	for i in range(1, corners.size() - 1):
		var a := corners[0]
		var b := corners[i]
		var c := corners[i + 1]
		var normal := (a - c).cross(a - b)
		if normal.length_squared() < 1e-16:
			continue
		normal = normal.normalized()
		if normal.dot(out) < 0.0:
			normal = -normal
			var swap := b
			b = c
			c = swap
		points.append_array([a, b, c])
		normals.append_array([normal, normal, normal])


## Four corners, each a place and which way it faces.
static func _smooth_quad(points: PackedVector3Array, normals: PackedVector3Array, a: Array, b: Array, c: Array, d: Array) -> void:
	for three: Array in [[a, b, c], [a, c, d]]:
		var normal: Vector3 = (three[0][0] - three[2][0]).cross(three[0][0] - three[1][0])
		if normal.length_squared() < 1e-16:
			continue
		if normal.dot(three[0][1] + three[1][1] + three[2][1]) < 0.0:
			three = [three[0], three[2], three[1]]
		for corner: Array in three:
			points.append(corner[0])
			normals.append(corner[1])


func _add_faces(points: PackedVector3Array, normals: PackedVector3Array, at: Transform3D, color: Color, look: String) -> void:
	var corners := PackedInt32Array(range(points.size()))
	_store(points, normals, corners, at, at.basis, color, look)


func _put(shape: String, at: Transform3D, angle: Basis, color: Color, look: String) -> void:
	var parts := _shape(shape)
	_store(parts[0], parts[1], parts[2].duplicate(), at, angle, color, look)


func _store(points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array, at: Transform3D, angle: Basis, color: Color, look: String) -> void:
	if look == "":
		look = _look_of(color)
	if not _points.has(look):
		_points[look] = PackedVector3Array()
		_normals[look] = PackedVector3Array()
		_colors[look] = PackedColorArray()
		_corners[look] = PackedInt32Array()
	var first := _points[look].size()
	_points[look].append_array(place * at * points)
	_normals[look].append_array(Transform3D(place.basis.orthonormalized() * angle, Vector3.ZERO) * normals)
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	_colors[look].append_array(colors)
	for i in corners.size():
		corners[i] += first
	_corners[look].append_array(corners)


## The points, normals and corners of a shape, made once.
static func _shape(called: String) -> Array:
	if not _shapes.has(called):
		var words := called.split(" ")
		var mesh: PrimitiveMesh
		match words[0]:
			"box":
				mesh = BoxMesh.new()
				mesh.size = Vector3.ONE
			"gable":
				mesh = PrismMesh.new()
				mesh.size = Vector3(float(words[1]), float(words[2]), float(words[3]))
			_:
				mesh = CylinderMesh.new()
				mesh.top_radius = float(words[1])
				mesh.bottom_radius = float(words[2])
				mesh.height = float(words[3])
				mesh.radial_segments = int(words[4])
				mesh.rings = 0
		var arrays := mesh.get_mesh_arrays()
		_shapes[called] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX]]
	return _shapes[called]


## Everything so far as one mesh.
func join() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for look in _points:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points[look]
		arrays[Mesh.ARRAY_NORMAL] = _normals[look]
		arrays[Mesh.ARRAY_COLOR] = _colors[look]
		arrays[Mesh.ARRAY_INDEX] = _corners[look]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _paint(look))
	return mesh


## Everything as a single surface, for what people wear and carry. It's drawn in one go, and a
## crowd that wears the same is too. The "tunic" look takes its color from whoever wears it.
func join_worn() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var marks := PackedVector2Array()
	var feel := PackedVector2Array()
	var corners := PackedInt32Array()
	for look in _points:
		var first := points.size()
		var count := _points[look].size()
		var how: Vector3 = WORN.get(look, Vector3(1.0, 0.0, 1.0))
		points.append_array(_points[look])
		normals.append_array(_normals[look])
		for color in _colors[look]:
			colors.append(Color(color, how.z))
		var mark := PackedVector2Array()
		mark.resize(count)
		mark.fill(Vector2(float(look == "tunic"), float(look == "glow")))
		marks.append_array(mark)
		mark.fill(Vector2(how.x, how.y))
		feel.append_array(mark)
		for corner in _corners[look]:
			corners.append(first + corner)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = marks
	arrays[Mesh.ARRAY_TEX_UV2] = feel
	arrays[Mesh.ARRAY_INDEX] = corners
	var rough := ImporterMesh.new()  # It can also make simpler versions, for farther away.
	rough.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	rough.generate_lods(60.0, 25.0, [])
	var mesh := rough.get_mesh()
	if _worn.is_empty():
		for shader: Shader in [preload("res://shaders/worn.gdshader"), preload("res://shaders/worn_tunic.gdshader")]:
			var paint := ShaderMaterial.new()
			paint.shader = shader
			paint.set_shader_parameter("weave", Textures.bumps())
			_worn.append(paint)
	mesh.surface_set_material(0, _worn[int(_points.has("tunic"))])
	mesh.surface_set_name(0, "tunic" if _points.has("tunic") else "worn")
	return mesh


## Puts a joined mesh somewhere. Past `reach` meters it isn't drawn, for small things indoors.
static func show(parent: Node3D, mesh: Mesh, reach := 0.0) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	if reach > 0.0:
		shown.visibility_range_end = reach
		shown.visibility_range_end_margin = 4.0
	parent.add_child(shown)
	return shown


## The same rules as Shapes: steel is bluish and light, linen is pale, wood is warm.
static func _look_of(color: Color) -> String:
	if color.s < 0.16 and color.b >= color.r and color.v > 0.5:
		return "steel"
	if color.v > 0.76 and color.s < 0.5:
		return "plain"
	return "wood" if color.s >= 0.16 and (color.h < 0.17 or color.h > 0.97) else "grain"


static func _paint(look: String) -> StandardMaterial3D:
	if not _paints.has(look):
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 1.0
		match look:
			"steel":
				paint.metallic = 0.75
				paint.roughness = 0.36
			"wood":
				Shapes._cover(paint, "wood", 1.0)
			"grain":
				Shapes._cover(paint, "grain", 0.9)
			"stone":
				Shapes._cover(paint, "masonry", 0.42)
			"handle":  # Polished wood, seen up close.
				Shapes._cover(paint, "wood", 3.2)
				paint.roughness = 0.62
			"iron":  # Dark and oiled, like the barrel of a gun.
				paint.metallic = 0.7
				paint.roughness = 0.40
			"brass":
				paint.metallic = 0.6
				paint.roughness = 0.34
			"glass":
				paint.metallic = 0.4
				paint.roughness = 0.06
			"leather":
				Shapes.add_weave(paint)
				paint.uv1_scale = Vector3.ONE * 7.0
				paint.roughness = 0.66
			"cloth":
				Shapes.add_weave(paint)
			"skin":
				paint.roughness = 0.72
			"glow":
				paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paints[look] = paint
	return _paints[look]
