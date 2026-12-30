extends SceneTree
## Bakes the cave mesh from CaveLayout using naive surface nets:
##   godot --headless --path . --script res://tools/build_cave.gd

const Layout := preload("res://cave/cave_layout.gd")
const Baked := preload("res://cave/cave_mesh.gd")
const CELL := 0.25
const CHUNK := 24.0
## The mesh is cut open here, just above the water, so the springs have no lid.
const TOP := 0.6
const OUT := "res://cave/cave_mesh.res"

var dims: Vector3i
var origin: Vector3
var field := PackedFloat32Array()
var rough := PackedFloat32Array()
var touched := PackedInt32Array()


func _init() -> void:
	var passages := []
	for key in Layout.PASSAGES:
		passages.append(Layout.samples(Layout.PASSAGES[key][0]))
	_allocate(passages)
	for passage in passages:
		var last := Vector3.INF
		for s in passage:
			# Small passages need closely spaced samples; big rooms do not.
			if last.distance_to(s[0]) >= minf(s[1], s[2]) * 0.3 or s == passage[-1]:
				_carve(s[0], s[1], s[2])
				last = s[0]
	_roughen()
	for p in Layout.PILLARS:
		_fill_pillar(p[0], p[1], p[2])
	var cave := Baked.new()
	cave.chunks = _extract()
	_scatter(cave)
	var triangles := 0
	for chunk in cave.chunks:
		triangles += chunk.surface_get_array_index_len(0) / 3
	var err := ResourceSaver.save(cave, OUT, ResourceSaver.FLAG_COMPRESS)
	print("cave: %d triangles in %d chunks, %d rocks, %d plates, save result %d" % [
		triangles, cave.chunks.size(), cave.rocks.size(), cave.plates.size() / 2, err])
	quit(0 if err == OK else 1)


func _allocate(passages: Array) -> void:
	var box := AABB(passages[0][0][0], Vector3.ZERO)
	for passage in passages:
		for s in passage:
			var r := Vector3(s[1], s[2], s[1]) * 1.5 + Vector3.ONE
			box = box.merge(AABB(s[0] - r, r * 2.0))
	origin = box.position
	box.end.y = TOP
	dims = Vector3i((box.size / CELL).ceil()) + Vector3i.ONE
	field.resize(dims.x * dims.y * dims.z)
	field.fill(1.0)
	rough.resize(field.size())


func _index(x: int, y: int, z: int) -> int:
	return x + dims.x * (y + dims.y * z)


func _grid_range(low: Vector3, high: Vector3) -> Array[Vector3i]:
	var a := Vector3i(((low - origin) / CELL).floor()).clamp(Vector3i.ZERO, dims - Vector3i.ONE)
	var b := Vector3i(((high - origin) / CELL).ceil()).clamp(Vector3i.ZERO, dims - Vector3i.ONE)
	return [a, b]


## Negative field values are water, positive are rock.
func _carve(center: Vector3, half_width: float, half_height: float) -> void:
	var r := Vector3(half_width, half_height, half_width)
	var small := minf(half_width, half_height)
	# Rooms get a flatter silt floor; tight passages keep their full height.
	var floor_y := center.y - half_height * (0.7 if half_height > 1.0 else 1.0)
	var bounds := _grid_range(center - r * 1.4 - Vector3.ONE * 0.5, center + r * 1.4 + Vector3.ONE * 0.5)
	for z in range(bounds[0].z, bounds[1].z + 1):
		for y in range(bounds[0].y, bounds[1].y + 1):
			for x in range(bounds[0].x, bounds[1].x + 1):
				var p := origin + Vector3(x, y, z) * CELL
				var d := (((p - center) / r).length() - 1.0) * small
				d = maxf(d, floor_y - p.y)
				var i := _index(x, y, z)
				if d < field[i]:
					if field[i] == 1.0:
						touched.append(i)
					field[i] = d
					rough[i] = clampf((small - 0.45) * 0.45, 0.02, 0.7)


func _roughen() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.22
	noise.fractal_octaves = 3
	for i in touched:
		var g := _coords(i)
		var p := origin + Vector3(g.x, g.y * 1.8, g.z) * CELL
		# Limestone dissolves in layers, which leaves ledges along the bedding planes.
		var layer := noise.get_noise_3d(p.x * 0.25, p.y * 3.2, p.z * 0.25)
		field[i] += (noise.get_noise_3dv(p) + 0.45 * smoothstep(-0.2, 0.2, layer) - 0.22) * rough[i]


func _coords(i: int) -> Vector3i:
	return Vector3i(i % dims.x, (i / dims.x) % dims.y, i / (dims.x * dims.y))


func _fill_pillar(bottom: Vector3, top: Vector3, radius: float) -> void:
	var pad := Vector3.ONE * (radius + 0.6)
	var bounds := _grid_range(bottom.min(top) - pad, bottom.max(top) + pad)
	for z in range(bounds[0].z, bounds[1].z + 1):
		for y in range(bounds[0].y, bounds[1].y + 1):
			for x in range(bounds[0].x, bounds[1].x + 1):
				var p := origin + Vector3(x, y, z) * CELL
				var near := Geometry3D.get_closest_point_to_segment(p, bottom, top)
				var r := radius * (1.0 + 0.3 * sin(p.y * 2.1) + 0.15 * sin(p.y * 5.3))
				var i := _index(x, y, z)
				field[i] = maxf(field[i], r - p.distance_to(near))


## Lies loose rock on floors, in drifts, and keeps the tight passages clear.
func _scatter(cave: Resource) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var drifts := FastNoiseLite.new()
	drifts.seed = 3
	drifts.frequency = 0.16
	var cornflakes: Vector3 = Layout.PLACES.Cornflakes[0]
	for chunk in cave.chunks:
		var arrays: Array = chunk.surface_get_arrays(0)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in positions.size():
			var at := positions[i]
			var from_cornflakes := at.distance_to(cornflakes)
			if from_cornflakes < 4.5 and normals[i].y < 0.5 and rng.randf() < 0.55 * (1.0 - from_cornflakes / 4.5):
				cave.plates.append(at)
				cave.plates.append(normals[i])
			if normals[i].y < 0.7 or at.y > -1.0:
				continue
			var chance := clampf(drifts.get_noise_3dv(at) * 0.5 - 0.02, 0.0, 0.12)
			if rng.randf() > chance or not _has_headroom(at):
				continue
			# Mostly gravel, with a few blocks.
			cave.rocks.append(Vector4(at.x, at.y, at.z, 0.03 + 0.26 * pow(rng.randf(), 4.0)))


func _has_headroom(at: Vector3) -> bool:
	for up in [0.5, 0.9, 1.3]:
		var g := Vector3i(((at + Vector3.UP * up - origin) / CELL).round())
		if g.y >= dims.y or field[_index(g.x, g.y, g.z)] >= 0.0:
			return false
	return true


func _extract() -> Array[ArrayMesh]:
	var offsets := PackedInt32Array()
	var corner := PackedVector3Array()
	for c in 8:
		var o := Vector3i(c & 1, (c >> 1) & 1, (c >> 2) & 1)
		corner.append(Vector3(o))
		offsets.append(_index(o.x, o.y, o.z))
	var edges := []
	for a in 8:
		for bit in [1, 2, 4]:
			if not a & bit:
				edges.append([a, a | bit])

	var position := {}
	var normal := {}
	var values := PackedFloat32Array()
	values.resize(8)
	for i in touched:
		var g := _coords(i)
		if g.x >= dims.x - 1 or g.y >= dims.y - 1 or g.z >= dims.z - 1:
			continue
		var inside := 0
		for c in 8:
			values[c] = field[i + offsets[c]]
			if values[c] < 0.0:
				inside += 1
		if inside == 0 or inside == 8:
			continue
		var total := Vector3.ZERO
		var count := 0
		for e in edges:
			var va := values[e[0]]
			var vb := values[e[1]]
			if (va < 0.0) != (vb < 0.0):
				total += corner[e[0]].lerp(corner[e[1]], va / (va - vb))
				count += 1
		var gradient := Vector3.ZERO
		for c in 8:
			gradient += (corner[c] - Vector3.ONE * 0.5) * values[c]
		position[i] = origin + (Vector3(g) + total / count) * CELL
		# The surface faces the water, where the field is lower.
		normal[i] = -gradient.normalized()

	var chunks := {}
	var step := [1, dims.x, dims.x * dims.y]
	for i in touched:
		var here := field[i] < 0.0
		for axis in 3:
			var other: int = i + step[axis]
			if other >= field.size() or here == (field[other] < 0.0):
				continue
			var u: int = step[(axis + 1) % 3]
			var v: int = step[(axis + 2) % 3]
			var q := [i, i - u, i - u - v, i - v]
			if not q.all(func(cell): return position.has(cell)):
				continue
			if here:
				q.reverse()
			var key := Vector3i((position[i] / CHUNK).floor())
			if not chunks.has(key):
				chunks[key] = {}
				chunks[key].slots = {}
				chunks[key].cells = []
				chunks[key].indices = PackedInt32Array()
			var chunk: Dictionary = chunks[key]
			for n in [0, 2, 1, 0, 3, 2]:
				if not chunk.slots.has(q[n]):
					chunk.slots[q[n]] = chunk.cells.size()
					chunk.cells.append(q[n])
				chunk.indices.append(chunk.slots[q[n]])

	var meshes: Array[ArrayMesh] = []
	for key in chunks:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(chunks[key].cells.map(func(c): return position[c]))
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(chunks[key].cells.map(func(c): return normal[c]))
		arrays[Mesh.ARRAY_INDEX] = chunks[key].indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		meshes.append(mesh)
	return meshes
