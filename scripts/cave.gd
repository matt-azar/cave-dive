class_name Cave
extends StaticBody3D
## Loads the baked cave mesh and adds collision.

const MESH: ArrayMesh = preload("res://cave/cave_mesh.res")


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var grain := NoiseTexture2D.new()
	grain.width = 512
	grain.height = 512
	grain.seamless = true
	grain.generate_mipmaps = true
	grain.noise = noise
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/rock.gdshader")
	rock.set_shader_parameter("grain", grain)

	var visual := MeshInstance3D.new()
	visual.mesh = MESH
	visual.material_override = rock
	add_child(visual)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(MESH.get_faces())
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
