class_name LineWork
extends Node3D
## Laying, tying and reeling in line, and following any line by touch.
## One button does what fits the moment: start a line, tie off, tie in, or reel back in.

const GRAB_REACH := 1.3
const TIE_REACH := 1.4
const MIN_TIE_SPACING := 2.0
const HAND := Vector3(0.0, -0.2, -0.95)

## Reels carried: [name, length in feet].
var reels: Array = [["primary reel", 400.0], ["jump spool", 100.0], ["jump spool", 100.0], ["safety spool", 150.0]]
var lines: CaveLines
var diver: Diver
## Set by the player: a hand closed around the line.
var reaching := false
## The line in the diver's hand, from CaveLines.nearest(), or empty.
var held := {}
## The line being laid, and the reel it comes from.
var laying: CaveLines.Line
var reel: Array = []
## True where the way up is open water.
var in_open_water := func(_at: Vector3) -> bool: return false
## Fading message about what the hands feel.
var feel := ""

var _tail := MeshInstance3D.new()
var _clear_point := Vector3.ZERO
var _feel_time := 0.0


func _init(all: CaveLines, target: Diver) -> void:
	lines = all
	diver = target


func _ready() -> void:
	add_child(_tail)


func hand() -> Vector3:
	return diver.global_transform * HAND


## Line still on the reel, in feet.
func remaining() -> float:
	return reel[1] - (laying.length() + laying.ties[-1].distance_to(hand())) * CaveLines.FEET if laying else 0.0


## What the line button would do now, or an empty string.
func prompt() -> String:
	var action := _action()
	match action.get("do", ""):
		"start":
			return "Tie off the %s" % reels[0][0] if reels else ""
		"tie":
			return "Tie off"
		"tie_in":
			return "Tie in to the %s" % action.near.line.title
		"undo":
			return "Untie and reel in"
		"pick_up":
			return "Pick up the %s and reel in" % action.line.title
	return ""


func _action() -> Dictionary:
	var at := hand()
	if laying:
		if at.distance_to(laying.ties[-1]) < TIE_REACH and laying.ties.size() > 1:
			return {"do": "undo"}
		var near := lines.nearest(at, TIE_REACH, laying)
		if near and near.line != laying.from:
			return {"do": "tie_in", "near": near}
		if at.distance_to(laying.ties[-1]) < TIE_REACH:
			return {"do": "undo"}
		var rock := diver.rock_at_hand()
		return {"do": "tie", "at": rock.position + rock.normal * 0.06} if rock and at.distance_to(laying.ties[-1]) > MIN_TIE_SPACING else {}
	for line in lines.lines:
		if line.laid and at.distance_to(line.ties[-1]) < TIE_REACH:
			return {"do": "pick_up", "line": line}
	if reels.is_empty():
		return {}
	var near := lines.nearest(at, TIE_REACH)
	if near:
		return {"do": "start", "at": near.point, "from": near.line}
	var rock := diver.rock_at_hand()
	return {"do": "start", "at": rock.position + rock.normal * 0.06} if rock else {}


func use() -> void:
	var action := _action()
	match action.get("do", ""):
		"start":
			reel = reels.pop_front()
			laying = CaveLines.Line.new()
			laying.title = reel[0]
			laying.laid = true
			laying.complete = false
			laying.color = CaveLines.DIVER_LINE
			laying.from = action.get("from")
			laying.starts_in_open_water = in_open_water.call(action.at)
			laying.ties = PackedVector3Array([action.at])
			lines.add_line(laying)
			_clear_point = hand()
			_say("Tied off")
		"tie":
			_tie(action.at)
			_say("Tied off")
		"tie_in":
			_tie(action.near.point)
			laying.to = action.near.line
			laying.complete = true
			_say("Tied in to the %s" % action.near.line.title)
			_stow()
		"undo":
			laying.ties.remove_at(laying.ties.size() - 1)
			lines.redraw(laying)
			_clear_point = hand()
			if laying.ties.is_empty():
				lines.remove_line(laying)
				reels.push_front(reel)
				_say("Reel recovered")
				_stow()
			else:
				_say("Untied")
		"pick_up":
			laying = action.line
			reel = [laying.title, laying.get_meta("feet")]
			laying.to = null
			laying.complete = false
			laying.ties.remove_at(laying.ties.size() - 1)
			lines.redraw(laying)
			_clear_point = hand()
			_say("Reeling in")


func _tie(at: Vector3) -> void:
	laying.ties.append(at)
	lines.redraw(laying)
	_clear_point = hand()


func _stow() -> void:
	if laying:
		laying.set_meta("feet", reel[1])
	laying = null
	_tail.mesh = null


func _say(text: String) -> void:
	feel = text
	_feel_time = 2.5


func _physics_process(delta: float) -> void:
	_feel_time -= delta
	if _feel_time < 0.0:
		feel = ""
	if laying:
		_run_line()
	_follow(delta)


## Line pulled around a corner catches on it, the way real line does.
func _run_line() -> void:
	var at := hand()
	var last := laying.ties[-1]
	if _blocked(last, at):
		if _clear_point.distance_to(last) > 0.5 and not _blocked(last, _clear_point):
			laying.ties.append(_clear_point)
			laying.set_meta("bend_%d" % (laying.ties.size() - 1), true)
			lines.redraw(laying)
	else:
		_clear_point = at
		# Coming back, line that only bent around a corner comes free by itself.
		var bend := "bend_%d" % (laying.ties.size() - 1)
		if laying.ties.size() > 1 and laying.has_meta(bend) and not _blocked(laying.ties[-2], at) and at.distance_to(last) < 2.5:
			laying.remove_meta(bend)
			laying.ties.remove_at(laying.ties.size() - 1)
			lines.redraw(laying)
	if remaining() < 0.0:
		diver.apply_central_force((laying.ties[-1] - at).normalized() * 160.0)
		_say("The reel is empty")


func _process(_delta: float) -> void:
	if laying:
		var start := laying.ties[-1]
		var end := diver.get_global_transform_interpolated() * (HAND + Vector3(-0.12, 0.0, 0.1))
		if start.distance_to(end) > 0.05:
			_tail.mesh = CaveLines.string_mesh(PackedVector3Array([start, end]), laying.color, 0.002)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from.lerp(to, 0.04), to)
	query.exclude = diver.body_rids()
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## A loose grip on the line. It keeps the hand on the line and turns the body along it.
func _follow(delta: float) -> void:
	var before := held
	held = lines.nearest(hand(), GRAB_REACH if held.is_empty() else GRAB_REACH * 1.5) if reaching else {}
	if held.is_empty():
		return
	if before.is_empty():
		_say("Hand on the line")
	# Steady only the motion away from the line, so sliding along it stays free.
	var adrift := diver.linear_velocity.slide(held.exit)
	diver.apply_central_force(((held.point - hand()) * 220.0 - adrift * 60.0).limit_length(110.0))
	var forward := -diver.look_basis().z
	var along: Vector3 = held.exit if forward.dot(held.exit) > 0.0 else -held.exit
	if diver.kick > 0.0:
		diver.look_toward(forward.slerp(along, 1.0 - exp(-1.8 * delta)))
	for arrow in held.line.arrows:
		if arrow.distance_to(held.point) < 0.25:
			_say("Arrow under your fingers. It points %s" % ("ahead" if along == held.exit else "behind you"))
