class_name DiverModel
extends Node3D
## The body and equipment of a rebreather diver, animated from a Diver's own state. It moves nothing itself.
##
## The chest sits on the Diver, the thighs follow its hips body, and the knees and fins follow its shins body.
## Kicks are layered on that. The rest pose is swimming trim: thighs in line with the back, knees at about
## 90 degrees, and the fins level above them. Joints rest unturned, so every turn here is away from trim, about the
## diver's own axes: X right, Y up (the back), Z toward the fins.

const SCENE := preload("res://diver/diver.glb")
const HIPS := 0
## Render layer of the head, mask and helmet. The first-person camera leaves it out, but it still throws shadows.
const HEAD_LAYER := 1 << 19
## Everything of the diver is on this layer too, so a light can fall on the diver alone.
const DIVER_LAYER := 1 << 18
const SIDES: Array[String] = ["l", "r"]

## Leg poses at moments of each kick, in degrees: [time, spread, thigh out, knee straighter, toes out, sole turned in].
## Frog: the shins spread with the toes out and the soles turned to face back, sweep back and together until the soles
## face each other, then glide with the fins level. The knees never drop, so no thrust goes down at the silt.
const FROG := [
	[0.00, 12.0, 5.0, -3.0, 24.0, 28.0],
	[0.16, 25.0, 11.0, -6.0, 46.0, 58.0],
	[0.42, 14.0, 6.0, 20.0, 27.0, 70.0],
	[0.70, -4.0, -2.0, 38.0, 0.0, 66.0],
	[0.98, -4.0, -2.0, 40.0, -2.0, 14.0],
	[1.50, -3.0, -1.0, 36.0, 0.0, 0.0],
	[1.95, 3.0, 1.0, 9.0, 5.0, 4.0],
	[2.30, 12.0, 5.0, -3.0, 24.0, 28.0],
]
## Back kick: from straight and together, the feet flex out and the tops of the fins draw water toward the head.
const BACK := [
	[0.00, -3.0, -1.0, 42.0, 0.0, 0.0],
	[0.25, 0.0, 1.0, 42.0, 38.0, -34.0],
	[0.80, 24.0, 11.0, -6.0, 62.0, -48.0],
	[1.12, 9.0, 4.0, -4.0, 20.0, -4.0],
	[1.70, -3.0, -1.0, 42.0, 0.0, 0.0],
]
const FROG_SETTLED := 1.95
const SCULL := [0.0, 2.0, 1.0, 2.0, 3.0, 3.0]

## Raises the wrist handset to where it can be read.
var check_handset := false
## Where the diver looks, in world space. Follows the Diver's view.
var gaze := Basis.IDENTITY
## Direction the hand-held light points. The view sets this, so that the beam trails the eyes.
var aim := Basis.IDENTITY
## The handset's display. Add controls to it to draw on it. 640 by 380 pixels.
var screen := SubViewport.new()
var light_on := true: set = _set_light_on
var backups_on := false: set = _set_backups_on

var diver: Diver
var skeleton: Skeleton3D

var _bones := {}
var _parents := {}
## Where each joint rests, in the space of the model.
var _at := {}
## Turn of each joint this frame, in the space of the model.
var _turns := {}
var _places := {}
var _materials := {}
var _legs := {"l": PackedFloat32Array([0, 0, 0, 0, 0]), "r": PackedFloat32Array([0, 0, 0, 0, 0])}
var _feet := {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _bend := {"l": 0.0, "r": 0.0}
var _hands := {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _frog_time := FROG_SETTLED
var _back_time := 0.0
var _flutter_time := 0.0
var _flutter := 0.0
var _back := 0.0
var _turning := 0.0
var _check := 0.0
var _tuck := 0.0
var _time := 0.0
## Gas in the counterlungs, 0 to 1, where it is heading and how long that takes.
var _loop := 0.5
var _loop_goal := 0.5
var _breath_time := 2.0
var _hold := Vector3.ZERO
var _holding := false
var _grip := 0.0
var _started := false


func _init(target: Diver = null) -> void:
	diver = target


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	var scene := SCENE.instantiate()
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		_bones[bone] = i
		var parent := skeleton.get_bone_parent(i)
		_parents[bone] = skeleton.get_bone_name(parent) if parent >= 0 else ""
		_at[bone] = skeleton.get_bone_global_rest(i).origin
	_dress(scene)
	if diver:
		diver.body.breath_started.connect(_on_breath)


func _dress(scene: Node) -> void:
	screen.size = Vector2i(640, 380)
	screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	screen.transparent_bg = false
	screen.disable_3d = true
	add_child(screen)
	_materials = DiverFinish.all()
	_materials["backup"] = _materials["lamp"].duplicate()
	var shown := StandardMaterial3D.new()
	shown.albedo_color = Color.BLACK
	shown.roughness = 0.12
	shown.emission_enabled = true
	shown.emission_texture = screen.get_texture()
	shown.emission_energy_multiplier = 0.55
	_materials["screen"] = shown
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		# The pose leaves the rest bounds, so keep it from vanishing at the edge of the picture.
		mesh.extra_cull_margin = 1.0
		mesh.layers = DIVER_LAYER | (HEAD_LAYER if String(mesh.name).begins_with("head") else 1)
		for i in mesh.mesh.get_surface_count():
			var finish := mesh.mesh.surface_get_material(i).resource_name
			if finish == "lamp" and mesh.layers & HEAD_LAYER:
				finish = "backup"
			mesh.set_surface_override_material(i, _materials[finish])
	_set_light_on(light_on)
	_set_backups_on(backups_on)


func _set_light_on(value: bool) -> void:
	light_on = value
	if _materials.has("lamp"):
		_materials["lamp"].emission_energy_multiplier = 6.0 if value else 0.05


func _set_backups_on(value: bool) -> void:
	backups_on = value
	if _materials.has("backup"):
		_materials["backup"].emission_energy_multiplier = 4.0 if value else 0.05


## Where the hand-held light shines from, in world space, facing -Z.
func light_head() -> Transform3D:
	return global_transform * skeleton.get_bone_global_pose(_bones["light"]).orthonormalized()


## Where a backup light on the helmet shines from: 0 is the left one, 1 the right.
func backup_head(which: int) -> Transform3D:
	return global_transform * skeleton.get_bone_global_pose(_bones[["backup_l", "backup_r"][which]]).orthonormalized()


func _process(delta: float) -> void:
	if diver and diver.contact:
		follow(delta)


## Poses the whole body for this frame. The view calls nothing else, so the order of nodes doesn't matter much:
## the hands are placed from `gaze` and `aim`.
func follow(delta: float) -> void:
	_time += delta
	var chest := diver.get_global_transform_interpolated().orthonormalized()
	global_transform = chest
	var into := chest.basis.inverse()
	var thighs := (into * diver.hips.get_global_transform_interpolated().basis).orthonormalized()
	var shins := (into * diver.shins.get_global_transform_interpolated().basis).orthonormalized()
	_advance(delta)
	_trunk(thighs, into * gaze)
	_swim(thighs, thighs.inverse() * shins, delta)
	_arms(chest, delta)
	_apply()
	_breathe(delta)
	_started = true


# --- Trunk and head

func _trunk(thighs: Basis, look: Basis) -> void:
	# The back takes part of a bend at the waist, and the hips take the rest.
	var pelvis := Basis(Quaternion.IDENTITY.slerp(thighs.get_rotation_quaternion(), 0.45))
	_turns["hips"] = pelvis
	_turns["waist"] = Basis(Quaternion.IDENTITY.slerp(thighs.get_rotation_quaternion(), 0.22))
	_turns["chest"] = Basis.IDENTITY
	for side in SIDES:
		_turns["shoulder_" + side] = Basis.IDENTITY
	# At rest the face points down and ahead. The neck lifts it to where the diver looks, and the eyes do the rest.
	var eyes := skeleton.get_bone_global_rest(_bones["eyes"]).basis.orthonormalized()
	var wanted := (look * eyes.inverse()).orthonormalized().get_rotation_quaternion()
	_turns["head"] = Basis(Quaternion.IDENTITY.slerp(wanted, 0.85))
	_turns["neck"] = Basis(Quaternion.IDENTITY.slerp(wanted, 0.42))
	# Place the root so that the chest stays where it is.
	_places["hips"] = Vector3.ZERO
	_places["waist"] = pelvis * _from("hips", "waist")
	var chest: Vector3 = _places["waist"] + _turns["waist"] * _from("waist", "chest")
	var shift: Vector3 = _at["chest"] - chest
	_places["hips"] = shift
	_places["waist"] += shift
	_places["chest"] = _at["chest"]


func _from(a: String, b: String) -> Vector3:
	return _at[b] - _at[a]


# --- Kicks

func _advance(delta: float) -> void:
	var kicking := diver.kick > 0.05
	if kicking and not diver.fast:
		_frog_time = fmod(diver.kick_clock, diver.frog_period) * FROG[-1][0] / diver.frog_period
	elif _frog_time < FROG_SETTLED:
		# A stroke that has begun is finished, and then the legs wait in trim.
		_frog_time += delta
	_flutter = lerpf(_flutter, 1.0 if kicking and diver.fast else 0.0, 1.0 - exp(-7.0 * delta))
	if kicking and diver.fast:
		_flutter_time = diver.kick_clock
		_frog_time = FROG_SETTLED
	else:
		_flutter_time += delta
	var backing := diver.kick < -0.05
	_back = lerpf(_back, 1.0 if backing else 0.0, 1.0 - exp(-7.0 * delta))
	_back_time = fmod(_back_time + delta, BACK[-1][0]) if _back > 0.02 else 0.0
	var turn := (diver.global_basis.inverse() * diver.angular_velocity).y
	_turning = lerpf(_turning, clampf(turn / 0.7, -1.0, 1.0) * (0.0 if kicking or backing else 1.0), 1.0 - exp(-4.0 * delta))
	_tuck = lerpf(_tuck, diver.contact.squeeze, 1.0 - exp(-3.0 * delta))


static func _pose_at(keys: Array, time: float) -> PackedFloat32Array:
	var i := 0
	while i < keys.size() - 2 and time > keys[i + 1][0]:
		i += 1
	var t := smoothstep(keys[i][0], keys[i + 1][0], time)
	var pose := PackedFloat32Array()
	for k in range(1, 6):
		pose.append(lerpf(keys[i][k], keys[i + 1][k], t))
	return pose


func _swim(thighs: Basis, knee: Basis, delta: float) -> void:
	# The shins body rests bent by the knee's rest angle, which is trim here. Rock that straightens it straightens the legs.
	var euler := knee.get_euler(EULER_ORDER_YXZ)
	var pressed := clampf(1.0 + euler.x / deg_to_rad(diver.knee_rest_degrees), -0.35, 1.0) * 78.0
	var stroke := _pose_at(FROG, _frog_time) if _frog_time < FROG_SETTLED or diver.kick > 0.05 else PackedFloat32Array([0, 0, 0, 0, 0])
	var backing := _pose_at(BACK, _back_time)
	for s in 2:
		var side := SIDES[s]
		var out := 1.0 if side == "r" else -1.0
		var goal := PackedFloat32Array([0, 0, 0, 0, 0])
		for k in 5:
			var idle: float = SCULL[k + 1] * sin(_time * 0.8 + k * 0.7 + s * 1.9)
			goal[k] = lerpf(lerpf(stroke[k] + idle, backing[k], _back), 0.0, _flutter)
		# Turning on the spot: one fin pushes ahead while the other pushes back.
		var sweep := sin(_time * 5.2)
		var way := _turning * out
		goal[0] += absf(_turning) * 9.0 * (0.6 + 0.6 * sweep)
		goal[3] += absf(_turning) * 22.0
		goal[4] += way * 34.0 * (1.0 if cos(_time * 5.2) * way < 0.0 else 0.2)
		var pose: PackedFloat32Array = _legs[side]
		var ease := 1.0 - exp(-15.0 * delta) if _started else 1.0
		for k in 5:
			pose[k] = lerpf(pose[k], goal[k], ease)
		_legs[side] = pose
		# Less room, smaller kicks.
		var room := 1.0 - 0.55 * _tuck
		# Flutter: from the hips with a loose knee and ankle that follow late.
		var beat := (_flutter_time * 0.8 + 0.5 * s) * TAU
		var lift := deg_to_rad(11.0) * sin(beat) * _flutter * room
		var straight := deg_to_rad(pressed + pose[2] * room + _flutter * (44.0 + 26.0 * sin(beat - 1.1)) * (1.0 - pressed / 78.0 * 0.7))
		var flap := deg_to_rad(16.0) * sin(beat - 2.0) * _flutter * room

		var thigh := thighs * Basis(Vector3.UP, deg_to_rad(pose[1]) * out * room) \
			* Basis(Vector3.BACK, -deg_to_rad(pose[0]) * out * room) * Basis(Vector3.RIGHT, -lift)
		var shin := thigh * Basis(Vector3.UP, euler.y * 0.6) * Basis(Vector3.RIGHT, straight)
		# The ankle keeps the fin level as the knee opens, then turns it for the stroke.
		var level := thigh * Basis(Vector3.BACK, deg_to_rad(pose[0]) * out * room * 0.8) * Basis(Vector3.RIGHT, straight * 0.12 + flap)
		var foot := level * Basis(Vector3.UP, deg_to_rad(pose[3]) * out) * Basis(Vector3.BACK, deg_to_rad(pose[4]) * out)
		_turns["thigh_" + side] = thigh
		_turns["shin_" + side] = shin
		_turns["foot_" + side] = foot
		_place("thigh_" + side)
		_place("shin_" + side)
		_place("foot_" + side)
		_flex(side, foot, delta)


## Rubber fins bend against the water they push.
func _flex(side: String, foot: Basis, delta: float) -> void:
	var blade: Vector3 = _places["foot_" + side] + foot * Vector3(0.0, 0.0, 0.35)
	var speed: Vector3 = (blade - _feet[side]) / maxf(delta, 0.001) if _started else Vector3.ZERO
	_feet[side] = blade
	var through := speed + diver.global_basis.inverse() * (diver.linear_velocity - diver.current)
	var load := through.dot(foot.y)
	_bend[side] = lerpf(_bend[side], clampf(load * 0.30, -0.42, 0.42), 1.0 - exp(-14.0 * delta))
	_turns["fin_" + side] = foot * Basis(Vector3.RIGHT, _bend[side] * 0.55)
	_turns["tip_" + side] = foot * Basis(Vector3.RIGHT, _bend[side] * 1.35)


func _place(bone: String) -> void:
	var parent: String = _parents[bone]
	_places[bone] = _places[parent] + _turns[parent] * _from(parent, bone)


# --- Arms

func _arms(chest: Transform3D, delta: float) -> void:
	var into := chest.affine_inverse()
	var look := into.basis * gaze
	var eye: Vector3 = _at["eyes"]
	_check = lerpf(_check, 1.0 if check_handset else 0.0, 1.0 - exp(-6.0 * delta))
	_take_hold(chest)
	var drift := Vector3(sin(_time * 0.7), sin(_time * 0.9 + 1.0), sin(_time * 0.5)) * 0.006
	for side in SIDES:
		_place("shoulder_" + side)
		_place("arm_" + side)
		var out := 1.0 if side == "r" else -1.0
		var ahead := Vector3(0.19 * out, -0.235, -0.31).lerp(Vector3(0.11 * out, -0.17, -0.46), _tuck)
		if side == "r":
			ahead = ahead.lerp(Vector3(-0.15, -0.17, -0.40), _check)
		var goal := eye + look * ahead + drift * Vector3(out, 1.0, 1.0)
		if side == "r":
			goal = goal.lerp(into * _hold, _grip)
		_hands[side] = _hands[side].lerp(goal, 1.0 - exp(-18.0 * delta)) if _started else goal
		_reach(side, _hands[side], out, eye, into)


## Two-bone reach from the shoulder to a wrist position.
func _reach(side: String, wrist: Vector3, out: float, eye: Vector3, into: Transform3D) -> void:
	var arm := "arm_" + side
	var fore := "forearm_" + side
	var upper := _from(arm, fore)
	var lower := _from(fore, "hand_" + side)
	var from: Vector3 = _places[arm]
	var line := wrist - from
	var far := clampf(line.length(), 0.16, (upper.length() + lower.length()) * 0.985)
	line = line.normalized()
	# Elbows hang down and out.
	var pole := Vector3(out * 0.75, -0.8, 0.25)
	if side == "r":
		pole = pole.lerp(Vector3(1.0, -0.35, -0.5), _check)
	pole = (pole - line * pole.dot(line)).normalized()
	var along := (upper.length_squared() + far * far - lower.length_squared()) / (2.0 * far)
	var elbow := from + line * along + pole * sqrt(maxf(upper.length_squared() - along * along, 0.0))
	wrist = from + line * far
	var hinge := upper.cross(lower)
	var now := (elbow - from).cross(wrist - elbow)
	_turns[arm] = _axes(elbow - from, now) * _axes(upper, hinge).inverse()
	var turned := _axes(wrist - elbow, now) * _axes(lower, hinge).inverse()
	if side == "r":
		# Roll the forearm so the handset faces the eyes.
		var axis := (wrist - elbow).normalized()
		var face := turned * Vector3.UP
		face = (face - axis * face.dot(axis)).normalized()
		var to := eye - (elbow + wrist) * 0.5
		to = (to - axis * to.dot(axis)).normalized()
		turned = Basis(axis, face.signed_angle_to(to, axis) * lerpf(0.5, 1.0, _check) * (1.0 - _grip)) * turned
	_turns[fore] = turned
	_place(fore)
	_place("hand_" + side)
	if side == "l":
		# The hand turns to point the light, as far as a wrist can.
		var beam := skeleton.get_bone_global_rest(_bones["light"]).basis.orthonormalized()
		var wanted := (into.basis * aim * beam.inverse()).orthonormalized().get_rotation_quaternion()
		var held := turned.get_rotation_quaternion()
		var angle := held.angle_to(wanted)
		_turns["hand_l"] = Basis(held.slerp(wanted, minf(1.0, deg_to_rad(80.0) / maxf(angle, 0.001))))
	else:
		_turns["hand_r"] = turned * Basis(Vector3.RIGHT, -0.35 * _grip)


static func _axes(x: Vector3, up: Vector3) -> Basis:
	x = x.normalized()
	var z := x.cross(up).normalized()
	return Basis(x, z.cross(x), z)


## While pulling, the right hand holds one spot on the rock and the body moves past it.
func _take_hold(chest: Transform3D) -> void:
	var pulling := diver.pull and diver.rock_in_reach
	var holds := pulling and diver.pull_clock < diver.pull_time
	if holds and not _holding:
		var from: Vector3 = chest * (_at["arm_r"] as Vector3)
		var nearest := 0.62
		_hold = chest * Vector3(0.24, -0.25, -0.85)
		for way: Vector3 in [Vector3(0.3, -0.5, -1.0), Vector3(0.1, -1.0, -1.0), Vector3(0.9, -0.2, -1.0), Vector3(0.6, 0.3, -1.0), Vector3(0.2, -0.2, -1.0)]:
			var query := PhysicsRayQueryParameters3D.create(from, from + chest.basis * way.normalized() * nearest)
			query.exclude = diver.body_rids()
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if hit:
				_hold = hit.position + hit.normal * 0.05 - chest.basis * way.normalized() * 0.08
				nearest = from.distance_to(hit.position)
	_holding = holds
	_grip = lerpf(_grip, 1.0 if holds else 0.0, 0.25)


# --- Out to the skeleton

func _apply() -> void:
	for bone: String in _turns:
		var parent: String = _parents[bone]
		var turn: Basis = _turns[bone]
		if parent:
			turn = (_turns[parent] as Basis).inverse() * turn
		skeleton.set_bone_pose_rotation(_bones[bone], turn.orthonormalized().get_rotation_quaternion())
	skeleton.set_bone_pose_position(HIPS, _places["hips"])


## The counterlungs fill as the chest empties.
func _breathe(delta: float) -> void:
	_loop = move_toward(_loop, _loop_goal, delta / _breath_time)
	_materials["lung"].set_shader_parameter("swell", lerpf(-0.006, 0.007, smoothstep(0.0, 1.0, _loop)))


func _on_breath(inhale: bool, seconds: float) -> void:
	_loop_goal = 0.0 if inhale else 1.0
	_breath_time = maxf(seconds, 0.2)
