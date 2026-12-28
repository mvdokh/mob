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

static var _shapes: Dictionary[String, Array] = {}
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


func _put(shape: String, at: Transform3D, angle: Basis, color: Color, look: String) -> void:
	if look == "":
		look = _look_of(color)
	if not _points.has(look):
		_points[look] = PackedVector3Array()
		_normals[look] = PackedVector3Array()
		_colors[look] = PackedColorArray()
		_corners[look] = PackedInt32Array()
	var parts := _shape(shape)
	var first := _points[look].size()
	_points[look].append_array(place * at * (parts[0] as PackedVector3Array))
	_normals[look].append_array(Transform3D(place.basis * angle, Vector3.ZERO) * (parts[1] as PackedVector3Array))
	var colors := PackedColorArray()
	colors.resize(parts[0].size())
	colors.fill(color)
	_colors[look].append_array(colors)
	var corners: PackedInt32Array = parts[2].duplicate()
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
		_paints[look] = paint
	return _paints[look]
