class_name DiveReview
extends Node
## Records how the dive was done and judges it afterward against DivePlan. DiveLog supplies
## what went wrong. This adds the route, the turn, the goal, and what was done right.

## The dive counts once the diver has been this deep, in meters.
const STARTED_DEPTH := 5.0
const AT_SURFACE := 1.0
const SAMPLE_SECONDS := 1.0

var diver: Diver
var dive_log: DiveLog
var goal: DiveGoal
var hud: Hud
var line_work: LineWork
var prep: PreDive
## Drawn on the report, and used here to measure the way out.
var map: CaveMap

var started := false
var deepest := 0.0
## Farthest the diver was from open water, in meters, and what was left then.
var farthest := 0.0
var turn_seconds := 0.0
var turn_psi := 0.0
## Seconds in the cave without a line leading to open water.
var off_line := 0.0
var in_cave := 0.0
var in_silt := 0.0
## Longest time in the cave without reading the handset.
var unread := 0.0
var used_backup := false

var _clock := 0.0
var _since_look := 0.0


func _init(main: Node) -> void:
	diver = main.diver
	dive_log = main.dive_log
	goal = main.goal
	hud = main.hud
	line_work = main.line_work
	prep = main.prep


func _ready() -> void:
	map = CaveMap.new(diver)
	map.visible = false
	add_child(map)
	goal.taken_up.connect(func() -> void: dive_log.note("Freed the water logger"))


## True when the diver is up and can end the dive.
func can_end() -> bool:
	return started and diver.body.conscious and diver.depth() < AT_SURFACE and dive_log.in_daylight()


func _physics_process(delta: float) -> void:
	if not diver.body.conscious:
		return
	var depth := diver.depth()
	started = started or depth > STARTED_DEPTH
	deepest = maxf(deepest, depth)
	if dive_log.overhead:
		in_cave += delta
		off_line += delta if not (dive_log.has_line and dive_log.line_continuous) else 0.0
		in_silt += delta if dive_log.silted else 0.0
		_since_look = 0.0 if hud.instruments.visible else _since_look + delta
		unread = maxf(unread, _since_look)
		used_backup = used_backup or dive_log.view.primary.output() <= 0.0 and dive_log.view.beam() > 0.0
	else:
		_since_look = 0.0
	_clock += delta
	if _clock >= SAMPLE_SECONDS:
		_clock -= SAMPLE_SECONDS
		_sample()


func _sample() -> void:
	map.track.append(diver.global_position)
	var out := map.way_out(diver.global_position)
	if out > farthest:
		farthest = out
		turn_seconds = diver.rebreather.dive_seconds
		turn_psi = minf(diver.rebreather.oxygen.psi(), diver.rebreather.diluent.psi())


func outcome() -> String:
	if not diver.body.conscious:
		return "You did not come back."
	return "You brought the logger back." if goal.taken else "You came back without the logger. It can wait for another day."


func summary() -> String:
	var gas := diver.rebreather
	return "%s in the water      Deepest %d ft      Farthest in %d ft      Left: oxygen %d psi, diluent %d psi, bailout %d psi" % [
		clock(gas.dive_seconds), roundi(deepest * CaveLines.FEET), roundi(farthest * CaveLines.FEET),
		gas.oxygen.psi(), gas.diluent.psi(), gas.bailout.psi()]


## What the diver did, as {"right": [...], "wrong": [...]}. Only things that happened are judged.
func findings() -> Dictionary:
	var right: Array[String] = []
	var wrong: Array[String] = []
	var gas := diver.rebreather
	var back := diver.body.conscious

	var surface := dive_log.surface_mistakes()
	wrong.append_array(surface)
	if surface.is_empty():
		right.append("The unit was checked before you got it." if prep.handed_over else "You did every surface check, and the gear was sound.")

	if in_cave > 20.0:
		if off_line < 10.0:
			right.append("You had a line to open water the whole way.")
		else:
			wrong.append("You spent %s in the cave without a continuous line to open water. In silt you could not have found the way out." % clock(off_line))
		if in_silt < 1.0:
			right.append("You kept the water clear.")
		else:
			wrong.append("You were in silt you could not see through for %s. Frog kicks, and more height over the floor, avoid it." % clock(in_silt))
		if unread < DivePlan.LOOK_MINUTES * 60.0:
			right.append("You read your PO2 often. The longest gap was %s." % clock(unread))
		else:
			wrong.append("You went %s without reading the handset. PO2 can fall to nothing in that time, and you would not feel it." % clock(unread))
		var late := turn_seconds > DivePlan.TURN_MINUTES * 60.0
		var short := turn_psi < DivePlan.TURN_PSI
		if late or short:
			wrong.append("You turned late: %s into the dive with %d psi. The plan was %d minutes or %d psi." % [clock(turn_seconds), turn_psi, DivePlan.TURN_MINUTES, DivePlan.TURN_PSI])
		elif back:
			right.append("You turned within the plan, %s into the dive with %d psi." % [clock(turn_seconds), turn_psi])
		if used_backup:
			wrong.append("You dived on a backup light. Losing the primary ends the dive.")
	if back:
		var left := line_work.lines.lines.filter(func(line: CaveLines.Line) -> bool: return line.laid).size()
		if left > 0:
			wrong.append("You left %s in the cave. The next diver could follow it the wrong way." % ("1 line" if left == 1 else "%d lines" % left))
		elif in_cave > 20.0 and off_line < 10.0:
			right.append("You took your own lines out with you.")
	if gas.on_bailout and back:
		right.append("You got out on bailout.")
	return {"right": right, "wrong": wrong}


## Mistakes, failures and events as one timeline of [seconds, feet or -1, text].
func timeline() -> Array:
	var out: Array = dive_log.events.duplicate()
	for failure: Array in dive_log.failures:
		out.append([failure[0], -1, "%s. %s %s" % [str(failure[1]).trim_suffix("."), failure[2], failure[3]]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
