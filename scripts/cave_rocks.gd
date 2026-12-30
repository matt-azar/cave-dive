class_name CaveRocks
## Draws the loose rock and the Cornflakes plates that tools/build_cave.gd placed.
## They are for looks only and don't collide.

const CELL := 20.0


static func scatter(parent: Node3D, baked: CaveMesh, rock: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shapes := [_block(1), _block(2), _block(3)]
	var groups := {}
	for i in baked.rocks.size():
		var item := baked.rocks[i]
		var at := Vector3(item.x, item.y, item.z)
		var size := Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.45, 0.9), rng.randf_range(0.7, 1.2)) * item.w
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
		_add(groups, i % shapes.size(), at + Vector3.UP * size.y * 0.3, turn * Basis.from_scale(size))
	for key: Vector4i in groups:
		_draw(parent, shapes[key.w], groups[key], rock)

	var plates := {}
	for i in range(0, baked.plates.size(), 2):
		var out := baked.plates[i + 1]
		var lean := (out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))).normalized()
		var turn := Basis(Quaternion(Vector3.RIGHT, lean)) * Basis(Vector3.RIGHT, rng.randf() * TAU)
		var size := rng.randf_range(0.03, 0.10)
		_add(plates, 0, baked.plates[i] + lean * size * 0.1, turn * Basis.from_scale(Vector3(size, size * 0.09, size * 0.8)))
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(0.36, 0.17, 0.06)
	orange.roughness = 0.85
	for key in plates:
		_draw(parent, shapes[1], plates[key], orange)


static func _add(groups: Dictionary, shape: int, at: Vector3, turned: Basis) -> void:
	var cell := Vector3i((at / CELL).floor())
	groups.get_or_add(Vector4i(cell.x, cell.y, cell.z, shape), []).append(Transform3D(turned, at))


static func _draw(parent: Node3D, mesh: Mesh, places: Array, material: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = many
	visual.material_override = material
	parent.add_child(visual)


## A worn, rough block about 2 m across, before scaling.
static func _block(seed_value: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.55
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for p in ball.get_faces():
		# Push the sphere toward a box, then break up its faces.
		var boxy := p / maxf(maxf(absf(p.x), absf(p.y)), absf(p.z))
		tool.add_vertex(p.lerp(boxy, 0.45) * (0.85 + 0.3 * noise.get_noise_3dv(p * 1.7)))
	tool.generate_normals()
	return tool.commit()
