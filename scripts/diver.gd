class_name Diver
extends RigidBody3D
## Prone diver, head toward -Z. This node is the head, chest and rebreather. The hips and
## the shins are separate bodies that bend at the waist and knees, so the diver can snake
## through passages that a person would fit. The head looks freely within the neck limit and
## the body follows with limited strength.
##
## Joints, in meters behind the chest center: waist 0.30, knees 0.90, fin tips about 1.65.

## Loop volume at which the diver is trimmed.
const LOOP_TRIM := 5.6

@export_group("Kicks")
## Frog kick: one push, then a glide.
@export var frog_period := 2.3
@export var frog_push_time := 0.7
@export var frog_peak_force := 75.0
## Flutter kick: continuous, faster, but its downwash stirs up silt.
@export var flutter_force := 62.0
@export var back_kick_force := 20.0
@export var scull_force := 18.0

@export_group("Pulling")
## Pull and glide: hold the rock and pull, the usual way to move against strong flow.
@export var pull_reach := 1.0
@export var pull_period := 1.7
@export var pull_time := 0.7
@export var pull_peak_force := 210.0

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

@export_group("Joints")
## Muscle tone in N m per radian, and its damping.
@export var waist_tone := Vector2(70.0, 28.0)
@export var knee_tone := Vector2(26.0, 11.0)
@export var waist_limit_degrees := 65.0
@export var knee_limit_degrees := 80.0
## Knees are held bent with the fins up, clear of the silt. Rock can straighten them.
@export var knee_rest_degrees := 35.0

@export_group("Wing")
@export var inflate_rate := 1.6
@export var vent_rate := 2.4

## Inputs, set by the player script or by a test.
var kick := 0.0
var scull := 0.0
var fast := false
var inflate := false
var vent := false
var pull := false
var look_yaw := 0.0
var look_pitch := 0.0

var buoyancy := Buoyancy.new()
var rebreather := Rebreather.new()
var body := DiverBody.new()
var deco := Decompression.new()
## True while gas is really moving into the wing. An empty or shut diluent cylinder gives none.
var wing_flowing := false
## Moving water. Leave empty for still water.
var flow: CaveFlow
## Water velocity at the diver, in m/s.
var current := Vector3.ZERO
var hips := BodySegment.new()
var shins := BodySegment.new()
var contact: BodyContact
## Speed lost to the last hard knock, in m/s. Falls back to 0.
var bump := 0.0
## True when a hand can reach rock.
var rock_in_reach := false
## 0 to 1 strength of the current fin push, for camera motion.
var push := 0.0

## Seconds into the current run of kicks, and into the current pull. The model's limbs follow them.
var kick_clock := 0.0
var pull_clock := 0.0
var _last_velocity := Vector3.ZERO


func _ready() -> void:
	mass = 110.0
	inertia = Vector3(14.0, 14.0, 5.0)
	BodySegment.configure(self)
	BodySegment.add_capsule(self, Vector3(0.0, 0.0, -0.46), 0.11, 0.26)
	for x: float in [-0.09, 0.09]:
		BodySegment.add_capsule(self, Vector3(x, 0.0, 0.0), 0.12, 0.66)
		# The rebreather sits on the back and is the part that catches on low ceilings.
		BodySegment.add_capsule(self, Vector3(x * 0.8, 0.17, 0.02), 0.09, 0.52)

	hips.setup(45.0, Vector3(5.0, 5.0, 2.0), 0.3, 0.3, Vector3(0.22, 0.15, 0.15))
	shins.setup(25.0, Vector3(2.5, 2.5, 1.0), 0.15, 0.3, Vector3(0.2, 0.11, 0.11))
	for x: float in [-0.09, 0.09]:
		BodySegment.add_capsule(hips, Vector3(x, 0.0, 0.0), 0.09, 0.62)
		BodySegment.add_capsule(shins, Vector3(x, 0.0, 0.03), 0.06, 0.6)
	add_child(hips)
	add_child(shins)
	_arrange()
	_pin(self, hips, 0.3)
	_pin(hips, shins, 0.3)
	contact = BodyContact.new([self, hips, shins])
	buoyancy.trim_at(depth())


## Moves the whole diver, laid out straight. Use this instead of setting the transform.
func place(at: Transform3D) -> void:
	global_transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_arrange()
	reset_physics_interpolation()
	buoyancy.trim_at(depth())


func _arrange() -> void:
	hips.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.6))
	shins.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.2))
	for part in [hips, shins]:
		part.linear_velocity = Vector3.ZERO
		part.angular_velocity = Vector3.ZERO
		part.reset_physics_interpolation()


func _pin(front: RigidBody3D, back: RigidBody3D, behind: float) -> void:
	var joint := PinJoint3D.new()
	joint.top_level = true
	add_child(joint)
	joint.global_position = front.global_transform * Vector3(0.0, 0.0, behind)
	joint.node_a = joint.get_path_to(front)
	joint.node_b = joint.get_path_to(back)


func depth() -> float:
	return -global_position.y


func eyes() -> Vector3:
	return global_transform * Vector3(0.0, 0.06, -0.72)


## Middle of the fin blades.
func fins() -> Vector3:
	return shins.global_transform * Vector3(0.0, 0.0, 0.4)


func body_rids() -> Array[RID]:
	return [get_rid(), hips.get_rid(), shins.get_rid()]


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


## Present effort from 0 to 1.
func work() -> float:
	var effort := 0.0
	if kick != 0.0:
		effort = 1.0 if fast else 0.25
	elif scull != 0.0:
		effort = 0.2
	if pull and rock_in_reach:
		effort = maxf(effort, 0.6)
	return clampf(effort + contact.squeeze * 0.5, 0.0, 1.0)


## The wing fills from the diluent cylinder, so the same liters cost more gas at depth.
func _fill_wing(delta: float) -> void:
	var pressure := Buoyancy.pressure(depth())
	var gas := rebreather.diluent.take(inflate_rate * delta * pressure) if inflate else 0.0
	wing_flowing = gas > 0.0
	buoyancy.add(gas / pressure, depth())


func _physics_process(delta: float) -> void:
	if not body.conscious:
		kick = 0.0
		scull = 0.0
		inflate = false
		vent = false
		pull = false
	body.step(delta, work(), contact.squeeze, rebreather)
	rebreather.step(delta, depth(), body.burn(), body.ventilation(), body.exertion)
	deco.step(delta, depth(), rebreather.inspired_nitrogen())
	_fill_wing(delta)
	if vent:
		buoyancy.add(-vent_rate * delta, depth())
	# Expanding gas is dumped by the over-pressure valve.
	buoyancy.add(0.0, depth())

	current = flow.at(global_position) if flow else Vector3.ZERO
	var lift := Vector3.UP * (buoyancy.force(depth()) + _loop_lift() - _surface_weight())
	var chest_share := 1.0 - hips.share - shins.share
	apply_central_force(global_basis * _swim_force(delta) + lift * chest_share + _drag_force(self, chest_share))
	for part: BodySegment in [hips, shins]:
		part.apply_central_force(lift * part.share + _drag_force(part, part.share))
	_bend(self, hips, Basis.IDENTITY, waist_tone, waist_limit_degrees)
	_bend(hips, shins, Basis(Vector3.RIGHT, -deg_to_rad(knee_rest_degrees)), knee_tone, knee_limit_degrees)

	contact.press([
		[self, Vector3(0.27, 0.32, 0.18), [-0.2, 0.15]],
		[hips, hips.outline, [0.0]],
		[shins, shins.outline, [0.0]],
	], delta)
	apply_central_force(contact.friction(linear_velocity, pull))
	_feel_bumps(delta)
	apply_torque(_turn_torque())


func _feel_bumps(delta: float) -> void:
	var change := (linear_velocity - _last_velocity).length()
	_last_velocity = linear_velocity
	bump = maxf(change if change > 0.08 else 0.0, bump - delta * 0.6)


## Holds a joint near its rest pose with muscle tone, and firmly inside its limit.
func _bend(front: RigidBody3D, back: RigidBody3D, rest: Basis, tone: Vector2, limit_degrees: float) -> void:
	var target := front.global_basis.orthonormalized() * rest
	var error := (target * back.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if error.w < 0.0:
		error = -error
	var angle := error.get_angle()
	var torque := (front.angular_velocity - back.angular_velocity) * tone.y
	if angle > 0.001:
		var over := maxf(angle - deg_to_rad(limit_degrees), 0.0)
		torque += error.get_axis() * (angle * tone.x + over * 350.0)
	back.apply_torque(torque)
	front.apply_torque(-torque)


## Lift from more or less gas in the loop than normal.
func _loop_lift() -> float:
	var gas := rebreather.volume() - rebreather.water
	return (clampf(gas, 0.0, Rebreather.LOOP_FULL) - LOOP_TRIM) * Buoyancy.NEWTONS_PER_LITER


## Weight of whatever part of the diver is out of the water.
func _surface_weight() -> float:
	return clampf(0.35 - depth(), 0.0, 0.7) * 1400.0


## The nearest rock a hand can hold, or an empty dictionary.
func rock_at_hand() -> Dictionary:
	var hands := global_transform * Vector3(0.0, 0.0, -0.9)
	for direction: Vector3 in [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3(0, -0.7, -0.7)]:
		var query := PhysicsRayQueryParameters3D.create(hands, hands + global_basis * direction * pull_reach)
		query.exclude = body_rids()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			return hit
	return {}


func _pull_force(delta: float) -> float:
	rock_in_reach = not rock_at_hand().is_empty()
	if not pull or not rock_in_reach:
		pull_clock = 0.0
		return 0.0
	pull_clock = fmod(pull_clock + delta, pull_period)
	if pull_clock > pull_time:
		return 0.0
	push = sin(PI * pull_clock / pull_time)
	# Holding back kick as well pushes the diver backward out of a squeeze.
	return pull_peak_force * push * (-1.0 if kick < 0.0 else 1.0)


func _swim_force(delta: float) -> Vector3:
	push = 0.0
	var forward := 0.0
	if kick > 0.0:
		kick_clock += delta
		if fast:
			push = 0.75 + 0.25 * sin(kick_clock * TAU * 1.6)
			forward = flutter_force * push / 0.75
		else:
			var phase := fmod(kick_clock, frog_period)
			if phase < frog_push_time:
				push = sin(PI * phase / frog_push_time)
				forward = frog_peak_force * push
		forward *= kick
	else:
		# The next press starts with a push, so the controls respond at once.
		kick_clock = 0.0
		forward = back_kick_force * kick
	forward += _pull_force(delta)
	return Vector3(scull * scull_force, 0.0, -forward)


func _drag_force(body: RigidBody3D, share: float) -> Vector3:
	var v := (body.linear_velocity - current) * body.global_basis
	return body.global_basis * ((-v * v.abs() * drag - v * slow_drag) * share)


func _turn_torque() -> Vector3:
	var error := (look_basis() * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if error.w < 0.0:
		error = -error
	var torque := error.get_axis() * error.get_angle() * turn_stiffness if error.get_angle() > 0.001 else Vector3.ZERO
	return (torque - angular_velocity * turn_damping).limit_length(max_turn_torque * lerpf(1.0, 0.6, contact.squeeze))
