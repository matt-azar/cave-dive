class_name DiverView
extends Node3D
## First-person camera and the hand-held dive light. The light trails the view slightly.

@export var mouse_sensitivity := 0.0016
@export var eye_offset := Vector3(0.0, 0.05, -0.50)
## Set to 0 to turn off all camera motion that you didn't cause.
@export_range(0.0, 1.0) var camera_motion := 0.5

@export_group("Third person")
@export var chase_distance := 2.3
@export var chase_height := 0.45

var diver: Diver
## The diver's body and gear. In first person its head is left out of the picture.
var model: DiverModel
var third_person := false
var camera := Camera3D.new()
## The hand that holds the lights.
var light := Node3D.new()
var primary := DiveLight.new("Primary light", 180.0, 1.0)
var backups: Array[DiveLight] = [DiveLight.new("Backup light 1", 240.0, 0.3), DiveLight.new("Backup light 2", 240.0, 0.3)]

## Light reflected off the rock where the beam lands.
var bounce := OmniLight3D.new()

## Light scattered back by silt around the diver. Set by how thick the silt is.
var glare := OmniLight3D.new()

## Light from the rock around that falls back on the diver. Without it the diver is a black outline.
var fill := OmniLight3D.new()
var silt := 0.0

var _surge := 0.0
var _tightness := 0.0
var _grind := 0.0
var _knock := 0.0
var _noise := FastNoiseLite.new()
var _time := 0.0


func _init(target: Diver) -> void:
	diver = target
	model = DiverModel.new(target)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = 80.0
	camera.near = 0.04
	camera.far = 80.0
	add_child(camera)
	add_child(model)
	model.set_process(false) # Posed from _follow, once the camera is in place.
	# The handset draws its case around its screen, and the wrist has a real one, so only the screen is shown.
	var handset := Handset.new(diver)
	handset.scale = Vector2(2.0, 2.0)
	handset.position = Vector2(-28.0, -28.0)
	model.screen.add_child(handset)
	add_child(light)
	primary.add_spots([_spot(13.0, 55.0, 42.0, 1.4, true), _spot(58.0, 9.0, 20.0, 1.5, false)])
	for backup in backups:
		backup.add_spots([_spot(9.0, 16.0, 26.0, 1.6, true), _spot(40.0, 1.6, 10.0, 1.5, false)])
	primary.on = true
	for lamp in lamps():
		light.add_child(lamp)
	bounce.omni_range = 11.0
	bounce.omni_attenuation = 1.4
	bounce.light_specular = 0.0
	bounce.light_volumetric_fog_energy = 0.0
	bounce.light_color = Color(0.95, 0.9, 0.75)
	add_child(bounce)
	fill.omni_range = 7.0
	fill.omni_attenuation = 0.6
	fill.light_specular = 0.4
	fill.light_volumetric_fog_energy = 0.0
	fill.light_color = Color(0.85, 0.92, 0.85)
	fill.light_cull_mask = DiverModel.DIVER_LAYER
	add_child(fill)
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
	bounce.visible = beam() > 0.0 and not hit.is_empty()
	if hit:
		var distance := from.distance_to(hit.position)
		bounce.global_position = bounce.global_position.lerp(hit.position - aim * minf(0.8, distance * 0.5), 0.3)
		bounce.light_energy = lerpf(bounce.light_energy, 2.6 * beam() / (1.0 + distance * 0.18), 0.3)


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
		var turn: Vector2 = event.relative * mouse_sensitivity * Settings.of("look_speed")
		if Settings.of("invert_look"):
			turn.y = -turn.y
		diver.look_yaw = wrapf(diver.look_yaw - turn.x, -PI, PI)
		diver.look_pitch = clampf(diver.look_pitch - turn.y, -1.45, 1.45)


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

	var aim := light.global_basis.get_rotation_quaternion().slerp(
		view.get_rotation_quaternion(), 1.0 - exp(-9.0 * delta))
	glare.light_energy = 1.2 * beam() * silt / (silt + 1.5)
	model.gaze = view
	model.aim = Basis(aim)
	model.light_on = primary.on
	model.backups_on = backups[0].on or backups[1].on
	model.follow(delta)
	light.global_transform = Transform3D(Basis(aim), model.light_head().origin)
	for i in backups.size():
		backups[i].global_transform = Transform3D(Basis(aim), model.backup_head(i).origin)
	camera.cull_mask = 0xFFFFF if third_person else 0xFFFFF & ~(DiverModel.HEAD_LAYER | DiverModel.DIVER_LAYER)
	if third_person:
		_chase(view)
	fill.light_energy = (0.7 if third_person else 0.3) * beam()
	fill.global_position = camera.global_position + Vector3.UP * 0.5


## Pulls the camera back behind the diver, and closer where rock is in the way.
func _chase(view: Basis) -> void:
	var from := diver.get_global_transform_interpolated().origin
	var to := from + view * Vector3(0.0, chase_height, chase_distance)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = diver.body_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.global_position = from.lerp(hit.position, 0.9) if hit else to
	# Under the surface, which hides the diver from above.
	camera.global_position.y = minf(camera.global_position.y, -0.2)


## Head jolts from scraping and knocks. This is the main way the player feels tight rock.
func _rock_motion(delta: float) -> Vector3:
	var contact := diver.contact
	_tightness = lerpf(_tightness, contact.squeeze, 1.0 - exp(-3.0 * delta))
	_grind = lerpf(_grind, clampf(contact.scrape / 40.0, 0.0, 1.0), 1.0 - exp(-12.0 * delta))
	_knock = maxf(_knock * exp(-7.0 * delta), clampf(diver.bump * 2.5, 0.0, 1.0))
	var amount := (_grind * 0.012 + _knock * 0.02) * camera_motion * 2.0
	return Vector3(_noise.get_noise_1d(_time * 900.0), _noise.get_noise_1d(_time * 900.0 + 5000.0),
		_noise.get_noise_1d(_time * 700.0 + 9000.0) * 1.5) * amount


func lamps() -> Array[DiveLight]:
	return [primary, backups[0], backups[1]]


## Brightness of the brightest light: 1 for the primary, 0 in the dark.
func beam() -> float:
	return maxf(primary.output(), maxf(backups[0].output(), backups[1].output()))


## Steps through the backups: first, second, off. A dead one stays dark in the hand.
func next_backup() -> void:
	if backups[0].on:
		backups[0].on = false
		backups[1].on = true
	elif backups[1].on:
		backups[1].on = false
	else:
		backups[0].on = true
