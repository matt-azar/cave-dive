extends Node
## Swims the whole planned dive with an autopilot: reel in, jump, logger, home, report.
## It takes about two minutes:
##   godot --headless --fixed-fps 60 --quit-after 120000 --path . res://tests/test_dive.tscn

const TIES := 4

var failures := 0
var main: Node3D
var diver: Diver
var work: LineWork
var pilot: Autopilot
var going_out := false
var _tick := 0
var _ties := 0


func _ready() -> void:
	Engine.max_fps = 0
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.prep.complete_all()
	main._enter_water()
	main.set_process(false)
	diver = main.diver
	work = main.line_work
	pilot = Autopilot.new(diver, main.cave.flow)
	pilot.on_tick = _hands
	var gold: CaveLines.Line = main.cave.lines.lines[0]
	var white: CaveLines.Line = main.cave.lines.lines[1]

	_check(not main.review.can_end(), "the dive can't end before it starts")
	_say(await pilot.swim(PackedVector3Array([Vector3(0, -2, 0)])), "reached the Ear")
	_say(await pilot.swim(_part(Autopilot.route(CaveLayout.MAIN), Vector3(0, -2, 0), gold.ties[1])), "reached the gold line")
	await _reach(gold.ties[1])
	_check(work.laying == null and main.cave.lines.reaches_open_water(gold), "ran the reel to the gold line")

	var fork := _closest(gold.ties, white.ties[0])
	_say(await pilot.swim(_part(Autopilot.route(CaveLayout.MAIN), diver.global_position, fork)), "reached the junction")
	await _reach(fork)
	work.use()
	_check(work.laying != null and work.laying.from == gold, "started the jump from the gold line")
	await _reach(white.ties[0])
	_check(main.cave.lines.reaches_open_water(white), "the jump joins the white line")

	var handle: Vector3 = main.goal.handle()
	var right := Autopilot.route(CaveLayout.RIGHT)
	_say(await pilot.swim(_part(right, diver.global_position, handle)), "reached the Bone Room")
	await _reach(handle)
	main.goal.working = true
	for i in 60 * 40:
		if main.goal.taken:
			break
		_hover(handle)
		await get_tree().physics_frame
	main.goal.working = false
	_say(main.goal.taken, "freed the logger")

	going_out = true
	var home := _part(right, diver.global_position, white.ties[0])
	_say(await pilot.swim(home), "back at the jump")
	await _reel_in()
	_say(await pilot.swim(_part(Autopilot.route(CaveLayout.MAIN), diver.global_position, gold.ties[1])), "back at the reel")
	await _reel_in()
	_say(await pilot.swim(_part(Autopilot.route(CaveLayout.MAIN), diver.global_position, Vector3(0, -1.5, 0))), "back in the Ear")
	for i in 60 * 40:
		if main.review.can_end():
			break
		diver.look_toward(Vector3(0, 0.1, -1))
		pilot.hold_depth(0.0)
		await get_tree().physics_frame
	pilot.stop()
	_say(main.review.can_end(), "at the surface")
	main._end_dive()
	await get_tree().process_frame
	var found: Dictionary = main.review.findings()
	print(main.review.outcome(), "\n", main.review.summary())
	print("Right:\n  ", "\n  ".join(found.right), "\nWrong:\n  ", "\n  ".join(found.wrong))
	for event in main.review.timeline():
		print("  ", event)
	var minutes: float = diver.rebreather.dive_seconds / 60.0
	_check(minutes > 8.0 and minutes < 20.0, "the dive took %.1f minutes" % minutes)
	_check(work.reels.size() == 4, "every reel came home")
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


## What a careful diver's hands do on the way.
func _hands() -> void:
	_tick += 1
	main.hud.instruments.visible = _tick % 3600 < 180
	if _tick % 6:
		return
	var what := work.prompt()
	if going_out:
		if work.laying and what.begins_with("Untie") or what.begins_with("Pick up"):
			work.use()
	elif what.begins_with("Tie in") or _ties == 0 and what == "Tie off the primary reel" and diver.depth() > 3.0 or _ties > 0 and _ties < TIES and what == "Tie off":
		work.use()
		_ties += 1


## Brings the hand to a point and acts there.
func _reach(at: Vector3) -> void:
	for i in 60 * 30:
		if (work.hand()).distance_to(at) < 0.9:
			break
		_hover(at)
		await get_tree().physics_frame
		_hands()
	pilot.stop()


func _hover(at: Vector3) -> void:
	var gap := at - diver.global_position
	diver.look_toward(gap)
	diver.limit_neck()
	var reach := -LineWork.HAND.z
	diver.kick = 1.0 if gap.length() > reach + 0.5 else (-1.0 if gap.length() < reach - 0.3 else 0.0)
	diver.pull = false
	pilot.hold_depth(at.y + 0.3)


## Follows the diver's own line back to its start, untying on the way.
func _reel_in() -> void:
	for i in 60 * 120:
		var mine: Array = main.cave.lines.lines.filter(func(line: CaveLines.Line) -> bool: return line.laid)
		var line: CaveLines.Line = work.laying if work.laying else (mine[-1] if mine else null)
		if line == null or line.ties.is_empty():
			break
		_hover(line.ties[-1])
		await get_tree().physics_frame
		_hands()
	pilot.stop()


func _part(path: PackedVector3Array, from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := 0
	var b := 0
	for i in path.size():
		if path[i].distance_to(from) < path[a].distance_to(from):
			a = i
		if path[i].distance_to(to) < path[b].distance_to(to):
			b = i
	var out := path.slice(mini(a, b), maxi(a, b) + 1)
	if a > b:
		out.reverse()
	return out


func _closest(points: PackedVector3Array, to: Vector3) -> Vector3:
	var best := points[0]
	for point in points:
		if point.distance_to(to) < best.distance_to(to):
			best = point
	return best


## Checks a step and prints the time and place.
func _say(ok: bool, text: String) -> void:
	_check(ok, "%s at %s, %d ft" % [text, DiveReview.clock(diver.rebreather.dive_seconds), diver.depth() * CaveLines.FEET])


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1
