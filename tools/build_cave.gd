extends SceneTree
## Bakes the cave mesh from CaveLayout using naive surface nets:
##   godot --headless --path . --script res://tools/build_cave.gd

const Layout := preload("res://cave/cave_layout.gd")
const CELL := 0.25
const OUT := "res://cave/cave_mesh.res"

var dims: Vector3i
var origin: Vector3
var field := PackedFloat32Array()
var rough := PackedFloat32Array()


func _init() -> void:
	var passages := [Layout.samples(Layout.MAIN), Layout.samples(Layout.DEAD_END)]
	_allocate(passages)
	for passage in passages:
		for s in passage:
			_carve(s[0], s[1], s[2])
	_roughen()
	for p in Layout.PILLARS:
		_fill_pillar(p[0], p[1], p[2])
	var mesh := _extract()
	var err := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	print("cave: %d triangles, save result %d" % [mesh.surface_get_array_index_len(0) / 3, err])
	quit(0 if err == OK else 1)


func _allocate(passages: Array) -> void:
	var box := AABB(passages[0][0][0], Vector3.ZERO)
	for passage in passages:
		for s in passage:
			var r := Vector3(s[1], s[2], s[1]) * 1.5 + Vector3.ONE
			box = box.merge(AABB(s[0] - r, r * 2.0))
	origin = box.position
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
					field[i] = d
					rough[i] = clampf((small - 0.45) * 0.45, 0.03, 0.7)


func _roughen() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.22
	noise.fractal_octaves = 3
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var i := _index(x, y, z)
				if field[i] < 1.0:
					var p := origin + Vector3(x, y * 1.8, z) * CELL
					field[i] += noise.get_noise_3dv(p) * rough[i]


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


func _extract() -> ArrayMesh:
	var corner: Array[Vector3i] = []
	for c in 8:
		corner.append(Vector3i(c & 1, (c >> 1) & 1, (c >> 2) & 1))
	var edges := []
	for a in 8:
		for bit in [1, 2, 4]:
			if not a & bit:
				edges.append([a, a | bit])

	var cell_vertex := {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var values := PackedFloat32Array()
	values.resize(8)
	for z in dims.z - 1:
		for y in dims.y - 1:
			for x in dims.x - 1:
				var inside := 0
				for c in 8:
					var o := corner[c]
					values[c] = field[_index(x + o.x, y + o.y, z + o.z)]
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
						total += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), va / (va - vb))
						count += 1
				var gradient := Vector3.ZERO
				for c in 8:
					gradient += (Vector3(corner[c]) - Vector3.ONE * 0.5) * values[c]
				cell_vertex[_index(x, y, z)] = vertices.size()
				vertices.append(origin + (Vector3(x, y, z) + total / count) * CELL)
				# The surface faces the water, where the field is lower.
				normals.append(-gradient.normalized())

	var step := [1, dims.x, dims.x * dims.y]
	for z in range(1, dims.z - 1):
		for y in range(1, dims.y - 1):
			for x in range(1, dims.x - 1):
				var i := _index(x, y, z)
				var here := field[i] < 0.0
				for axis in 3:
					if here == (field[i + step[axis]] < 0.0):
						continue
					var u: int = step[(axis + 1) % 3]
					var v: int = step[(axis + 2) % 3]
					var q := [cell_vertex[i], cell_vertex[i - u], cell_vertex[i - u - v], cell_vertex[i - v]]
					if here:
						q.reverse()
					indices.append_array([q[0], q[2], q[1], q[0], q[3], q[2]])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
