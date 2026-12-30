extends Node3D
## Physics checks, run without a window:
##   godot --headless --fixed-fps 60 --path . res://tests/test_diver.tscn

var failures := 0
var cave: Cave


func _ready() -> void:
	Engine.max_fps = 0
	await _buoyancy()
	await _speeds()
	cave = Cave.new()
	add_child(cave)
	await _flow()
	await _cave_run()
	await _squeeze_blocks_turning()
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame


func _spawn(at: Vector3) -> Diver:
	var diver := Diver.new()
	diver.position = at
	add_child(diver)
	return diver


func _buoyancy() -> void:
	var diver := _spawn(Vector3(500, -15, 0))
	await _wait(10)
	_check(absf(diver.depth() - 15.0) < 0.05, "trimmed diver holds depth (%.2f m)" % diver.depth())
	diver.vent = true
	await _wait(0.3)
	diver.vent = false
	await _wait(10)
	var early := -diver.linear_velocity.y
	await _wait(25)
	var late := -diver.linear_velocity.y
	_check(early > 0.02 and late > early, "a small vent sinks, faster with depth (%.2f then %.2f m/s)" % [early, late])
	diver.free()


func _speeds() -> void:
	var results := {}
	for fast in [false, true]:
		var diver := _spawn(Vector3(500, -15, 0))
		diver.kick = 1.0
		diver.fast = fast
		await _wait(12)
		var from := diver.position
		await _wait(11.5)
		results[fast] = from.distance_to(diver.position) / 11.5
		if not fast:
			diver.kick = 0.0
			from = diver.position
			await _wait(8)
			var glide := from.distance_to(diver.position)
			_check(glide > 0.6 and glide < 4.0, "glides %.1f m after the last kick" % glide)
		diver.free()
	_check(results[false] > 0.25 and results[false] < 0.55, "frog kick cruises at %.2f m/s" % results[false])
	_check(results[true] > 0.7 and results[true] < 1.1, "flutter kick swims at %.2f m/s" % results[true])


func _flow() -> void:
	var lips: Vector3 = CaveLayout.MAIN[10][0]
	var room: Vector3 = CaveLayout.MAIN[5][0]
	_check(cave.flow.at(lips).z > 0.3, "the Lips blow outward at %.2f m/s" % cave.flow.at(lips).length())
	_check(cave.flow.at(room).length() < 0.15, "the gallery is gentle at %.2f m/s" % cave.flow.at(room).length())
	var moved := {}
	for mode in ["drift", "frog", "pull"]:
		var diver := _spawn(lips)
		diver.flow = cave.flow
		diver.look_toward(Vector3(0.05, 0, -1))
		diver.kick = 0.0 if mode == "drift" else 1.0
		diver.pull = mode == "pull"
		await _wait(5)
		moved[mode] = lips.z - diver.position.z
		diver.free()
	_check(moved.drift < -0.5, "drifts out of the Lips (%.1f m in 5 s)" % moved.drift)
	_check(moved.pull > moved.frog + 0.5 and moved.pull > 0.5, "pulling beats frog kicks there (%.1f m against %.1f m)" % [moved.pull, moved.frog])


func _cave_run() -> void:
	var routes := {
		"surface to 800 ft on the main line": [CaveLayout.MAIN.slice(0, 25), false],
		"back out along the right line": [CaveLayout.RIGHT, true],
		"White Room": [CaveLayout.WHITE_ROOM, false],
		"Hill 400": [CaveLayout.HILL, false],
		"keyhole bypass": [CaveLayout.KEYHOLE_BYPASS, true],
		"gallery to the Eye and the surface": [CaveLayout.EYE_PASSAGE, true],
	}
	for route in routes:
		var path := CaveLayout.samples(routes[route][0], 1.0).map(func(s): return s[0])
		if routes[route][1]:
			path.reverse()
		# The first and last samples of the springs are above the water.
		path = path.filter(func(p): return p.y < -0.5)
		var diver := _spawn(path[0])
		diver.flow = cave.flow
		diver.look_toward(path[2] - path[0])
		diver.basis = diver.look_basis()
		var seconds := await _swim(diver, path, 1500.0)
		_check(seconds > 0.0, "swims %s (%.0f s)" % [route, seconds])
		diver.free()


## Follows waypoints using only the player's inputs. Returns seconds taken, or -1.
func _swim(diver: Diver, path: Array, limit: float) -> float:
	var target := 0
	diver.kick = 1.0
	for tick in int(limit * 60):
		while target < path.size() and diver.position.distance_to(path[target]) < 1.3:
			target += 1
		if target == path.size():
			return tick / 60.0
		var to: Vector3 = path[target] - diver.position
		diver.look_toward(to)
		diver.limit_neck()
		diver.kick = 1.0 if (-diver.global_basis.z).angle_to(to) < 0.9 else 0.0
		diver.pull = diver.current.length() > 0.2
		var wanted := clampf(to.y * 0.4, -0.3, 0.3)
		var correction := wanted - diver.linear_velocity.y - diver.buoyancy.force(diver.depth()) * 0.01
		diver.inflate = correction > 0.05
		diver.vent = correction < -0.05
		await get_tree().physics_frame
	print("      stuck near %s heading for %s" % [diver.position, path[mini(target, path.size() - 1)]])
	return -1.0


func _squeeze_blocks_turning() -> void:
	var middle: Vector3 = CaveLayout.WHITE_ROOM[2][0]
	var ahead: Vector3 = (CaveLayout.WHITE_ROOM[3][0] - CaveLayout.WHITE_ROOM[1][0]).normalized()
	var turned := {}
	for place in ["squeeze", "chamber"]:
		var diver := _spawn(middle if place == "squeeze" else CaveLayout.BONE_ROOM[0])
		diver.look_toward(ahead)
		diver.global_basis = diver.look_basis()
		await _wait(0.5)
		for i in 8 * 60:
			diver.look_toward(-ahead.rotated(Vector3.UP, 0.1))
			diver.limit_neck()
			await get_tree().physics_frame
		turned[place] = rad_to_deg((-diver.global_basis.z).angle_to(ahead))
		diver.free()
	_check(turned.chamber > 150.0, "can turn around in the chamber (%.0f degrees)" % turned.chamber)
	_check(turned.squeeze < 90.0, "cannot turn around in the squeeze (%.0f degrees)" % turned.squeeze)
