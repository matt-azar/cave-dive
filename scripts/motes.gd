class_name Motes
extends MultiMeshInstance3D
## Drifting particles that give a sense of speed in open water.

const COUNT := 9000

var view: DiverView
var silt: Silt
var _drift := Vector3.ZERO
var _shader := ShaderMaterial.new()


func _init(target: DiverView, clouds: Silt) -> void:
	view = target
	silt = clouds


func _ready() -> void:
	_shader.shader = preload("res://shaders/motes.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	quad.material = _shader
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in COUNT:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)


func _process(delta: float) -> void:
	_drift += view.diver.current * delta
	_shader.set_shader_parameter("drift", _drift)
	_shader.set_shader_parameter("light_pos", view.light.global_position)
	_shader.set_shader_parameter("light_dir", -view.light.global_basis.z)
	_shader.set_shader_parameter("light_on", 1.0 if view.beam_on() else 0.0)
	view.silt = silt.at_face
	_shader.set_shader_parameter("silt", silt.at_face)
