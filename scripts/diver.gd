class_name Diver
extends RigidBody3D
## Prone diver, head toward -Z. The body is a real capsule that turns with limited torque,
## so tight passages physically stop you from turning around. The head looks freely
## within the neck limit and the body follows.

@export_group("Kicks")
## Frog kick: one push, then a glide.
@export var frog_period := 2.3
@export var frog_push_time := 0.7
@export var frog_peak_force := 75.0
## Flutter kick: continuous, faster, and later on it will stir up silt.
@export var flutter_force := 62.0
@export var back_kick_force := 20.0
@export var scull_force := 18.0

@export_group("Water")
## Quadratic drag in N per (m/s)^2 for sideways, vertical and forward motion.
@export var drag := Vector3(260.0, 330.0, 75.0)
## Linear drag that brings slow drifts to rest.
@export var slow_drag := 8.0

@export_group("Turning")
@export var turn_stiffness := 120.0
@export var turn_damping := 110.0
@export var max_turn_torque := 100.0
@export var neck_limit_degrees := 75.0

@export_group("Wing")
@export var inflate_rate := 1.6
@export var vent_rate := 2.4

## Inputs, set by the player script or by a test.
var kick := 0.0
var scull := 0.0
var fast := false
var inflate := false
var vent := false
var look_yaw := 0.0
var look_pitch := 0.0

var buoyancy := Buoyancy.new()
## 0 to 1 strength of the current fin push, for camera motion.
var push := 0.0

var _kick_clock := 0.0


func _ready() -> void:
	mass = 180.0
	inertia = Vector3(45.0, 45.0, 10.0)
	gravity_scale = 0.0
	can_sleep = false
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	contact_monitor = true
	max_contacts_reported = 4
	var material := PhysicsMaterial.new()
	material.friction = 0.25
	physics_material_override = material

	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.rotation.x = PI / 2.0
	add_child(collider)
	buoyancy.trim_at(depth())


func depth() -> float:
	return -global_position.y


func look_basis() -> Basis:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0))


func look_toward(direction: Vector3) -> void:
	look_yaw = atan2(-direction.x, -direction.z)
	look_pitch = clampf(asin(clampf(direction.normalized().y, -1.0, 1.0)), -1.45, 1.45)


## Keeps the head within the neck's range of the body.
func limit_neck() -> void:
	var body_forward := -global_basis.z
	var forward := -look_basis().z
	var limit := deg_to_rad(neck_limit_degrees)
	var angle := body_forward.angle_to(forward)
	if angle > limit and angle < PI - 0.01:
		look_toward(body_forward.slerp(forward, limit / angle))


func _physics_process(delta: float) -> void:
	if inflate:
		buoyancy.add(inflate_rate * delta, depth())
	if vent:
		buoyancy.add(-vent_rate * delta, depth())
	# Expanding gas is dumped by the over-pressure valve.
	buoyancy.add(0.0, depth())

	apply_central_force(Vector3.UP * buoyancy.force(depth()))
	apply_central_force(global_basis * (_swim_force(delta) + _drag_force()))
	apply_torque(_turn_torque())


func _swim_force(delta: float) -> Vector3:
	push = 0.0
	var forward := 0.0
	if kick > 0.0:
		_kick_clock += delta
		if fast:
			push = 0.75 + 0.25 * sin(_kick_clock * TAU * 1.6)
			forward = flutter_force * push / 0.75
		else:
			var phase := fmod(_kick_clock, frog_period)
			if phase < frog_push_time:
				push = sin(PI * phase / frog_push_time)
				forward = frog_peak_force * push
		forward *= kick
	else:
		# The next press starts with a push, so the controls respond at once.
		_kick_clock = 0.0
		forward = back_kick_force * kick
	return Vector3(scull * scull_force, 0.0, -forward)


func _drag_force() -> Vector3:
	var v := linear_velocity * global_basis
	return -v * v.abs() * drag - v * slow_drag


func _turn_torque() -> Vector3:
	var error := (look_basis() * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if error.w < 0.0:
		error = -error
	var torque := error.get_axis() * error.get_angle() * turn_stiffness if error.get_angle() > 0.001 else Vector3.ZERO
	return (torque - angular_velocity * turn_damping).limit_length(max_turn_torque)
