extends Node3D
## Line work checks, run without a window:
##   godot --headless --fixed-fps 60 --quit-after 9000 --path . res://tests/test_lines.tscn

var failures := 0
var diver := Diver.new()
var cave := Cave.new()
var work := LineWork.new(cave.lines, diver)


func _ready() -> void:
	Engine.max_fps = 0
	add_child(cave)
	add_child(diver)
	add_child(work)
	diver.flow = cave.flow
	work.in_open_water = func(at: Vector3) -> bool: return at.y > -9.0
	var gold := cave.lines.lines[0]

	# From the Ear to the gold line, tying off on the way.
	var path := CaveLayout.samples(CaveLayout.MAIN, 1.0).map(func(s: Array) -> Vector3: return s[0]).filter(func(p: Vector3) -> bool: return p.y < -4.0)
	diver.look_toward(Vector3(0, -1, -0.2))
	diver.place(Transform3D(diver.look_basis(), path[0]))
	var tied := 0
	var target := 0
	for tick in 60 * 110:
		var goal: Vector3 = gold.ties[1] if diver.global_position.distance_to(gold.ties[1]) < 9.0 else path[target]
		if diver.global_position.distance_to(path[target]) < 1.4:
			target += 1
		diver.look_toward(goal - diver.global_position)
		diver.limit_neck()
		diver.kick = 1.0
		diver.fast = true
		var climb := clampf((goal.y - diver.global_position.y) * 0.4, -0.4, 0.4) - diver.linear_velocity.y
		diver.inflate = climb > 0.1
		diver.vent = climb < -0.1
		var what := work.prompt()
		if what == "Tie off" and tied > 0 and tied < 4 and tick % 4 == 0 or what.begins_with("Tie off the") and tied == 0:
			work.use()
			tied += 1
		elif what.begins_with("Tie in"):
			work.use()
			break
		await get_tree().physics_frame
	_check(work.laying == null and tied > 0, "ran the primary reel to the gold line")
	_check(cave.lines.reaches_open_water(gold), "the gold line now leads to open water")
	_check(not cave.lines.reaches_open_water(cave.lines.lines[1]), "the side line still has a gap")

	# Follow the gold line inward by touch, steering only by the line.
	diver.fast = false
	diver.inflate = false
	diver.vent = false
	diver.look_toward(-(gold.ties[5] - gold.ties[6]))
	diver.place(Transform3D(diver.look_basis(), gold.ties[5] + Vector3(0.2, 0.3, 0.9)))
	work.reaching = true
	var from := diver.global_position
	var lost := 0
	for i in 60 * 40:
		await get_tree().physics_frame
		lost += int(work.held.is_empty())
	_check(lost == 0 and from.distance_to(diver.global_position) > 6.0, "followed the line by touch for %.0f m" % from.distance_to(diver.global_position))

	# Pick the reel line back up.
	work.reaching = false
	var laid: CaveLines.Line = cave.lines.lines[-1]
	diver.kick = 0.0
	for i in 60:
		if laid.ties.is_empty() or not laid in cave.lines.lines:
			break
		diver.place(Transform3D(diver.look_basis(), laid.ties[-1] - diver.look_basis() * LineWork.HAND))
		await get_tree().physics_frame
		work.use()
	_check(not laid in cave.lines.lines and work.reels.size() == 4, "reeled the line back in")
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1
