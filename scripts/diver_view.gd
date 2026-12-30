class_name DiverView
extends Node3D
## First-person camera and the hand-held dive light. The light trails the view slightly.

@export var mouse_sensitivity := 0.0016
@export var eye_offset := Vector3(0.0, 0.05, -0.50)
## Set to 0 to turn off all camera motion that you didn't cause.
@export_range(0.0, 1.0) var camera_motion := 0.5

var diver: Diver
var camera := Camera3D.new()
var light := Node3D.new()

## Light reflected off the rock where the beam lands.
var bounce := OmniLight3D.new()

## Light scattered back by silt around the diver. Set by how thick the silt is.
var glare := OmniLight3D.new()
var silt := 0.0

var _surge := 0.0
var _tightness := 0.0
var _grind := 0.0
var _knock := 0.0
var _noise := FastNoiseLite.new()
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
	light.add_child(_spot(13.0, 55.0, 42.0, 1.4, true))
	light.add_child(_spot(58.0, 9.0, 20.0, 1.5, false))
	bounce.omni_range = 11.0
	bounce.omni_attenuation = 1.4
	bounce.light_specular = 0.0
	bounce.light_volumetric_fog_energy = 0.0
	bounce.light_color = Color(0.95, 0.9, 0.75)
	add_child(bounce)
	glare.omni_range = 4.0
	glare.light_specular = 0.0
	glare.light_volumetric_fog_energy = 9.0
	light.add_child(glare)
	_follow(1.0)


func _physics_process(_delta: float) -> void:
	var from := light.global_position
	var aim := -light.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + aim * 25.0)
	query.exclude = diver.body_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	bounce.visible = light.visible and not hit.is_empty()
	if hit:
		var distance := from.distance_to(hit.position)
		bounce.global_position = bounce.global_position.lerp(hit.position - aim * minf(0.8, distance * 0.5), 0.3)
		bounce.light_energy = lerpf(bounce.light_energy, 2.6 / (1.0 + distance * 0.18), 0.3)


func _spot(angle: float, energy: float, distance: float, edge: float, shadows: bool) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.spot_angle = angle
	spot.spot_angle_attenuation = edge
	spot.spot_range = distance
	spot.spot_attenuation = 1.0
	spot.light_energy = energy
	spot.light_color = Color(0.82, 0.95, 1.0)
	spot.light_volumetric_fog_energy = 12.0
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
	sway += _rock_motion(delta)
	var view := diver.look_basis()
	camera.global_transform = Transform3D(view * Basis.from_euler(sway), body * eye_offset)
	camera.fov = lerpf(80.0, 74.0, _tightness)

	var hand := camera.global_position + view * Vector3(0.16, -0.14, 0.05)
	var aim := light.global_basis.get_rotation_quaternion().slerp(
		view.get_rotation_quaternion(), 1.0 - exp(-9.0 * delta))
	glare.light_energy = 1.2 * silt / (silt + 1.5)
	light.global_transform = Transform3D(Basis(aim), hand)


## Head jolts from scraping and knocks. This is the main way the player feels tight rock.
func _rock_motion(delta: float) -> Vector3:
	var contact := diver.contact
	_tightness = lerpf(_tightness, contact.squeeze, 1.0 - exp(-3.0 * delta))
	_grind = lerpf(_grind, clampf(contact.scrape / 40.0, 0.0, 1.0), 1.0 - exp(-12.0 * delta))
	_knock = maxf(_knock * exp(-7.0 * delta), clampf(diver.bump * 2.5, 0.0, 1.0))
	var amount := (_grind * 0.012 + _knock * 0.02) * camera_motion * 2.0
	return Vector3(_noise.get_noise_1d(_time * 900.0), _noise.get_noise_1d(_time * 900.0 + 5000.0),
		_noise.get_noise_1d(_time * 700.0 + 9000.0) * 1.5) * amount


func beam_on() -> bool:
	return light.visible
