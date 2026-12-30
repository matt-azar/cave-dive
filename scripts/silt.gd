class_name Silt
extends Node3D
## Sediment stirred off the floor. Each cloud drifts with the water, spreads and slowly settles.
## A flutter kick washes down onto the floor. A frog kick pushes straight back and barely reaches it.

## Cloud mass divided by its radius cubed is its density: light lost per meter at the center.
const START_RADIUS := 0.45
const MAX_CLOUDS := 220
const MAX_DRAWN := 24
const COLOR := Color(0.76, 0.66, 0.49)

## How fast clouds spread, in m^2/s.
@export var spread := 0.004
## Extra spread while a cloud is fresh and still churning.
@export var billow := 0.06
## Seconds for half of a cloud to settle.
@export var half_life := 420.0
## Mass per second from fins right at the floor.
@export var flutter_wash := 14.0
@export var frog_wash := 1.0
@export var back_wash := 3.0
## How far below the fins each kick still moves the floor, in meters.
@export var flutter_reach := 1.9
@export var frog_reach := 0.6
@export var body_wash := 4.0
@export var hand_wash := 2.0

var diver: Diver
## Light lost per meter at the diver's face. Visibility is roughly 4 divided by this.
var at_face := 0.0

var _clouds: Array[Cloud] = []
var _volumes: Array[FogVolume] = []


class Cloud:
	var at: Vector3
	var velocity: Vector3
	var mass: float
	var radius: float
	var age := 0.0
	## Distance carried by the water, so the cloud's texture moves with it.
	var drift := Vector3.ZERO
	var shape := Vector3(randf_range(0.9, 1.35), randf_range(0.5, 0.75), randf_range(0.9, 1.35))


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_make_volumes()


func _make_volumes() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var texture := NoiseTexture3D.new()
	texture.width = 32
	texture.height = 32
	texture.depth = 32
	texture.seamless = true
	texture.noise = noise
	texture.normalize = true
	for i in MAX_DRAWN:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/silt.gdshader")
		material.set_shader_parameter("noise", texture)
		material.set_shader_parameter("color", COLOR)
		var volume := FogVolume.new()
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		volume.material = material
		volume.visible = false
		volume.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(volume)
		_volumes.append(volume)


## Adds silt to the water. Nearby fresh clouds grow instead of making a new one.
func stir(at: Vector3, mass: float, velocity := Vector3.ZERO) -> void:
	if mass <= 0.0001:
		return
	at += Vector3(randf_range(-0.75, 0.75), randf_range(-0.1, 0.35), randf_range(-0.6, 0.6))
	for i in range(_clouds.size() - 1, maxi(_clouds.size() - 6, -1), -1):
		var cloud := _clouds[i]
		if cloud.radius < START_RADIUS * 1.6 and cloud.at.distance_to(at) < 0.3:
			cloud.velocity = cloud.velocity.lerp(velocity, mass / (cloud.mass + mass))
			cloud.at = cloud.at.lerp(at, mass / (cloud.mass + mass))
			cloud.mass += mass
			return
	var fresh := Cloud.new()
	fresh.at = at
	fresh.velocity = velocity
	fresh.mass = mass
	fresh.radius = START_RADIUS * randf_range(0.8, 1.2)
	_clouds.append(fresh)
	if _clouds.size() > MAX_CLOUDS:
		var weakest := 0
		for i in _clouds.size() - 1:
			if _clouds[i].mass < _clouds[weakest].mass:
				weakest = i
		_clouds.remove_at(weakest)


## Light lost per meter at a point.
func density_at(at: Vector3) -> float:
	var total := 0.0
	for cloud in _clouds:
		var r2 := at.distance_squared_to(cloud.at) / (cloud.radius * cloud.radius)
		if r2 < 1.0:
			total += cloud.mass / (cloud.radius ** 3) * (1.0 - r2)
	return total


func total_mass() -> float:
	return _clouds.reduce(func(sum: float, cloud: Cloud) -> float: return sum + cloud.mass, 0.0)


func _physics_process(delta: float) -> void:
	_kicks(delta)
	_contact(delta)
	for i in range(_clouds.size() - 1, -1, -1):
		var cloud := _clouds[i]
		cloud.velocity *= exp(-0.9 * delta)
		var water := diver.flow.at(cloud.at) if diver.flow else Vector3.ZERO
		var step := (water * 0.9 + cloud.velocity) * delta
		cloud.at += step
		cloud.drift += step
		cloud.age += delta
		# Moving water also breaks clouds up faster.
		cloud.radius = sqrt(cloud.radius ** 2 + 2.0 * (spread + billow * exp(-cloud.age / 4.0) + water.length() * 0.02) * delta)
		cloud.mass *= exp(-0.693 * delta / half_life)
		if cloud.mass / (cloud.radius ** 3) < 0.01:
			_clouds.remove_at(i)
	at_face = density_at(diver.eyes())


func _kicks(delta: float) -> void:
	var wash := 0.0
	var reach := 0.0
	if diver.kick > 0.0 and diver.fast:
		wash = flutter_wash
		reach = flutter_reach
	elif diver.kick > 0.0:
		wash = frog_wash
		reach = frog_reach
	elif diver.kick < 0.0 or diver.scull != 0.0:
		wash = back_wash
		reach = frog_reach
	if wash == 0.0:
		return
	var strength := diver.push if diver.kick > 0.0 else 0.6
	var fins := diver.fins()
	var floor_hit := _silty_floor(fins, reach)
	if floor_hit:
		var near := 1.0 - fins.distance_to(floor_hit.position) / reach
		var back := diver.global_basis.z * 0.35 + Vector3.UP * 0.12
		stir(floor_hit.position + Vector3.UP * 0.2, wash * strength * near * near * floor_hit.silt * delta, back)


func _contact(delta: float) -> void:
	if diver.contact.load > 5.0 and diver.contact.side.normalized().y < -0.4:
		var rubbing := clampf(diver.contact.scrape / 30.0, 0.08, 1.0)
		for part: Node3D in [diver, diver.hips]:
			var hit := _silty_floor(part.global_position, 0.7)
			if hit:
				stir(hit.position + Vector3.UP * 0.15, body_wash * 0.5 * rubbing * hit.silt * delta)
	if diver.pull and diver.rock_in_reach and diver.push > 0.1:
		var hands := diver.global_transform * Vector3(0.0, 0.0, -0.9)
		var hit := _silty_floor(hands, diver.pull_reach)
		if hit:
			stir(hit.position + Vector3.UP * 0.1, hand_wash * hit.silt * delta)


## The floor below a point and how much loose silt lies on it, or an empty dictionary.
func _silty_floor(from: Vector3, reach: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach)
	query.exclude = diver.body_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.4:
		return {}
	return {"position": hit.position, "silt": _cover(hit.position)}


## Strong flow keeps the floor swept. Slow side passages hold the most silt.
func _cover(at: Vector3) -> float:
	var speed := diver.flow.at(at).length() if diver.flow else 0.0
	return 1.0 / (1.0 + (speed / 0.2) ** 2)


func _process(_delta: float) -> void:
	if _volumes.is_empty():
		return
	var eye := diver.eyes()
	var near := _clouds.filter(func(c: Cloud) -> bool: return c.at.distance_to(eye) < 26.0 + c.radius)
	if near.size() > MAX_DRAWN:
		# Draw what matters most: dense clouds close by.
		near.sort_custom(func(a: Cloud, b: Cloud) -> bool: return _weight(a, eye) > _weight(b, eye))
	for i in MAX_DRAWN:
		var volume := _volumes[i]
		volume.visible = i < near.size()
		if volume.visible:
			volume.position = near[i].at
			volume.size = near[i].shape * near[i].radius * 2.6
			volume.material.set_shader_parameter("density", near[i].mass / (near[i].radius ** 3))
			volume.material.set_shader_parameter("drift", near[i].drift)


func _weight(cloud: Cloud, eye: Vector3) -> float:
	return cloud.mass / (1.0 + cloud.at.distance_squared_to(eye))
