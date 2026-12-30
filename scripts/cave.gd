class_name Cave
extends StaticBody3D
## The baked cave with its rock material, collision, guidelines and entrance details.

const BAKED: CaveMesh = preload("res://cave/cave_mesh.res")

var flow := CaveFlow.new()
var lines := CaveLines.new()


func _ready() -> void:
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/rock.gdshader")
	rock.set_shader_parameter("limestone", preload("res://textures/limestone.png"))
	rock.set_shader_parameter("silt", preload("res://textures/silt.png"))
	for mesh in BAKED.chunks:
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = rock
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(visual)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(mesh.get_faces())
		shape.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		add_child(collider)
	CaveRocks.scatter(self, BAKED, rock)
	add_child(lines)
	_add_log(Vector3(-1.9, -6.6, 0.6), Vector3(2.0, -5.0, 0.9), 0.22)
	_add_sign(Vector3(-0.6, -17.6, -10.5), 0.0)
	_add_sign(Vector3(-17.0, -8.9, -4.6), 0.4)


## The tree wedged across the Ear.
func _add_log(from: Vector3, to: Vector3, radius: float) -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.17, 0.12, 0.08)
	bark.roughness = 1.0
	bark.normal_enabled = true
	bark.normal_texture = _bark_normal()
	bark.uv1_scale = Vector3(2, 1, 1)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.8
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.material = bark
	var trunk := MeshInstance3D.new()
	trunk.mesh = mesh
	var along := (to - from).normalized()
	trunk.transform = Transform3D(Basis(Quaternion(Vector3.UP, along)), (from + to) * 0.5)
	add_child(trunk)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = mesh.height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = trunk.transform
	add_child(collider)


func _bark_normal() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	texture.as_normal_map = true
	texture.bump_strength = 14.0
	return texture


func _add_sign(at: Vector3, yaw: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.82, 0.8, 0.72)
	paint.roughness = 0.8
	var board := BoxMesh.new()
	board.size = Vector3(0.75, 0.55, 0.015)
	board.material = paint
	var plate := MeshInstance3D.new()
	plate.mesh = board
	plate.position = at
	plate.rotation.y = yaw
	add_child(plate)
	for row in [["STOP", 150, 0.13, Color(0.7, 0.05, 0.04)], ["Divers have died past this point.\nGo no farther without\ncave training and equipment.", 42, -0.09, Color.BLACK]]:
		var label := Label3D.new()
		label.text = row[0]
		label.font_size = row[1]
		label.pixel_size = 0.001
		label.outline_size = 0
		label.modulate = row[3]
		label.shaded = true
		label.position = Vector3(0, row[2], 0.012)
		plate.add_child(label)
