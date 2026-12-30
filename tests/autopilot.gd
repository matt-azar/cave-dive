class_name Autopilot
extends RefCounted
## Swims a diver along a path with the same inputs a player has. For tests and tools.

const STALL_SECONDS := 60

var diver: Diver
var flow: CaveFlow
## Seconds swum so far.
var seconds := 0.0
## Called every physics tick, for tests that act on the way.
var on_tick := func() -> void: pass


func _init(target: Diver, current: CaveFlow) -> void:
	diver = target
	flow = current


static func route(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for sample in CaveLayout.samples(points, 0.7):
		out.append(sample[0])
	return out


## Swims to the end of the path. Returns false if it stops making progress.
func swim(path: PackedVector3Array, close := 1.2) -> bool:
	var at := 0
	var ticks_since_progress := 0
	while diver.global_position.distance_to(path[-1]) > close:
		var best := at
		for i in range(at, mini(at + 8, path.size())):
			if diver.global_position.distance_to(path[i]) < diver.global_position.distance_to(path[best]):
				best = i
		if best > at:
			at = best
			ticks_since_progress = 0
		ticks_since_progress += 1
		if ticks_since_progress > STALL_SECONDS * 60 or not diver.body.conscious:
			stop()
			return false
		steer(path[mini(at + 3, path.size() - 1)])
		# Wedged: back off for a moment, then try again.
		if ticks_since_progress % 900 > 780:
			diver.kick = -1.0
		await diver.get_tree().physics_frame
		seconds += 1.0 / Engine.physics_ticks_per_second
		on_tick.call()
	stop()
	return true


func steer(goal: Vector3) -> void:
	diver.look_toward(goal - diver.global_position)
	diver.limit_neck()
	diver.kick = 1.0
	diver.pull = flow != null and flow.at(diver.global_position).length() > 0.3
	hold_depth(goal.y)


## Small corrections only, because every one costs diluent.
func hold_depth(y: float) -> void:
	var error := y - diver.global_position.y
	var drift := diver.linear_velocity.y
	var lift := diver.buoyancy.force(diver.depth())
	var wanted := clampf(error * 22.0 - drift * 60.0, -45.0, 45.0) if absf(error) > 0.35 or absf(drift) > 0.12 else 0.0
	diver.inflate = wanted - lift > 9.0
	diver.vent = wanted - lift < -9.0


func stop() -> void:
	diver.kick = 0.0
	diver.pull = false
	diver.inflate = false
	diver.vent = false
