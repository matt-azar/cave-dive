class_name DiverView
extends Node3D
## First-person camera and the hand-held dive light. The light trails the view slightly.

@export var mouse_sensitivity := 0.0016
@export var eye_offset := Vector3(0.0, 0.06, -0.72)
## Set to 0 to turn off all camera motion that you didn't cause.
@export_range(0.0, 1.0) var camera_motion := 0.5

var diver: Diver
var camera := Camera3D.new()
var light := Node3D.new()

var _surge := 0.0
var _time := 0.0


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = 80.0
	camera.near = 0.04
	camera.far = 80.0
	add_child(camera)
	add_child(light)
	light.add_child(_spot(12.0, 16.0, 30.0, 1.6, true))
	light.add_child(_spot(55.0, 2.2, 13.0, 1.8, false))
	_follow(1.0)


func _spot(angle: float, energy: float, distance: float, edge: float, shadows: bool) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.spot_angle = angle
	spot.spot_angle_attenuation = edge
	spot.spot_range = distance
	spot.spot_attenuation = 1.1
	spot.light_energy = energy
	spot.light_color = Color(0.82, 0.95, 1.0)
	spot.light_volumetric_fog_energy = 2.0
	spot.shadow_enabled = shadows
	spot.shadow_bias = 0.12
	spot.shadow_normal_bias = 2.5
	return spot


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		diver.look_yaw = wrapf(diver.look_yaw - event.relative.x * mouse_sensitivity, -PI, PI)
		diver.look_pitch = clampf(diver.look_pitch - event.relative.y * mouse_sensitivity, -1.45, 1.45)


func _process(delta: float) -> void:
	_follow(delta)


func _follow(delta: float) -> void:
	diver.limit_neck()
	_time += delta
	_surge = lerpf(_surge, diver.push, 1.0 - exp(-6.0 * delta))
	var body := diver.get_global_transform_interpolated()
	var sway := Vector3(
		sin(_time * 0.9) * 0.006 - _surge * 0.02,
		sin(_time * 0.6) * 0.006,
		sin(_time * 0.5) * 0.008,
	) * camera_motion
	var view := diver.look_basis()
	camera.global_transform = Transform3D(view * Basis.from_euler(sway), body * eye_offset)

	var hand := camera.global_position + view * Vector3(0.16, -0.14, 0.05)
	var aim := light.global_basis.get_rotation_quaternion().slerp(
		view.get_rotation_quaternion(), 1.0 - exp(-9.0 * delta))
	light.global_transform = Transform3D(Basis(aim), hand)


func beam_on() -> bool:
	return light.visible
