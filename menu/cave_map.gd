class_name CaveMap
extends Control
## Map of the cave with the diver on it, drawn from CaveLayout: a plan from above, and below
## it a side view on the same horizontal scale. The long side of the cave runs left to right.

const FEET := 3.28084
const PAPER := Color(0.02, 0.05, 0.06, 0.85)
const WALL := Color(0.62, 0.7, 0.7)
const SHALLOW := Color(0.2, 0.42, 0.46)
const DEEP := Color(0.09, 0.19, 0.25)
const WALL_WIDTH := 1.5
const LABEL_SIZE := 14
const PAD := 24.0
const ROUTE := Color(1.0, 0.5, 0.35, 0.8)
const DEPTH_STEP_FEET := 30

var diver: Diver
## Where the diver has been, drawn on the report after the dive.
## Leaves out the diver and the side view, for the plan at the surface.
var plan_only := false
var track := PackedVector3Array()

var _passages := {}
var _bounds := AABB()
## True when the cave is longer along Z than along X.
var _turned := false
var _scale := 1.0
var _plan := Vector2.ZERO
var _side := Vector2.ZERO
var _routes := AStar3D.new()


func _init(target: Diver) -> void:
	diver = target
	clip_contents = true
	for passage: String in CaveLayout.PASSAGES:
		_passages[passage] = CaveLayout.samples(CaveLayout.PASSAGES[passage][0], 0.7)
	var first := true
	for passage: String in _passages:
		for sample: Array in _passages[passage]:
			var half := Vector3(sample[1], sample[2], sample[1])
			var box := AABB(sample[0] - half, half * 2.0)
			_bounds = box if first else _bounds.merge(box)
			first = false
	_turned = _bounds.size.z > _bounds.size.x
	_link()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var low := _above(_bounds.position)
	var high := _above(_bounds.end)
	var area := Rect2(low, Vector2.ZERO).expand(high)
	var header := 8.0 if plan_only else 64.0
	var footer := 24.0 if plan_only else 52.0
	var labels := 66.0 if plan_only else 90.0
	var side_height := 0.0 if plan_only else _bounds.size.y
	var wide := (size.x - PAD * 2.0 - 36.0) / area.size.x
	var tall := (size.y - header - footer - labels * 2.0) / (area.size.y + side_height)
	_scale = maxf(minf(wide, tall), 0.1)
	var spare := size.y - header - footer - (area.size.y + side_height) * _scale
	var left := PAD + 36.0 - area.position.x * _scale
	_plan = Vector2(left, header + spare * 0.45 - area.position.y * _scale)
	_side = Vector2(left, size.y - footer - _bounds.size.y * _scale + _bounds.end.y * _scale)

	if not plan_only:
		_depth_marks(area)
	for side: bool in ([false] if plan_only else [false, true]):
		for wall: float in [WALL_WIDTH, 0.0]:
			for passage: String in _passages:
				_passage(_passages[passage], side, wall)
	for pillar: Array in CaveLayout.PILLARS:
		draw_circle(_on_plan((pillar[0] + pillar[1]) * 0.5), pillar[2] * _scale, WALL)
	for line: Array in CaveLayout.LINES:
		_guideline(_passages[line[0]], line[1], line[2])
	_route()
	for place: String in CaveLayout.PLACES:
		_label(place, CaveLayout.PLACES[place][0], CaveLayout.PLACES[place][1])
	_goal()
	_scale_bar()
	if not plan_only:
		_where()
		_marker()


## Meters on the plan, seen from above.
func _above(at: Vector3) -> Vector2:
	return Vector2(-at.z, at.x) if _turned else Vector2(at.x, at.z)


func _on_plan(at: Vector3) -> Vector2:
	return _plan + _above(at) * _scale


func _on_side(at: Vector3) -> Vector2:
	return _side + Vector2(_above(at).x, -at.y) * _scale


## Drawn once larger in the wall color and once in the fill color, so that passages that
## meet have one outline.
func _passage(samples: Array, side: bool, wall: float) -> void:
	for i in samples.size():
		var here: Vector2 = _on_side(samples[i][0]) if side else _on_plan(samples[i][0])
		var half: float = samples[i][2 if side else 1] * _scale + wall
		var color := WALL
		if wall == 0.0:
			var deep := clampf(-samples[i][0].y / maxf(-_bounds.position.y, 1.0), 0.0, 1.0)
			color = SHALLOW.lerp(DEEP, deep)
		if side:
			# Half-height is vertical, so a disc would stretch the ends of low passages.
			if i > 0:
				var before: Vector2 = _on_side(samples[i - 1][0])
				var half_before: float = samples[i - 1][2] * _scale + wall
				_strip(before, here, Vector2(0.0, half_before), Vector2(0.0, half), color)
				var width: float = minf(samples[i][1], samples[i][2]) * _scale + wall
				draw_rect(Rect2(here - Vector2(width, half), Vector2(width, half) * 2.0), color)
			continue
		draw_circle(here, half, color)
		if i > 0:
			var before: Vector2 = _on_plan(samples[i - 1][0])
			var across := (here - before).normalized().orthogonal()
			_strip(before, here, across * (samples[i - 1][1] * _scale + wall), across * half, color)


func _strip(from: Vector2, to: Vector2, from_half: Vector2, to_half: Vector2, color: Color) -> void:
	if from.distance_squared_to(to) < 0.01 or from_half.is_zero_approx():
		return
	draw_primitive([from - from_half, to - to_half, to + to_half, from + from_half], [color, color, color, color], [])


func _route() -> void:
	if track.size() < 2:
		return
	for side: bool in [false, true]:
		var points := PackedVector2Array()
		for at in track:
			points.append(_on_side(at) if side else _on_plan(at))
		draw_polyline(points, ROUTE, 2.0, true)


## A ring around the goal of the dive, in both views.
func _goal() -> void:
	for at: Vector2 in [_on_plan(DivePlan.GOAL)] + ([] if plan_only else [_on_side(DivePlan.GOAL)]):
		draw_arc(at, 7.0, 0.0, TAU, 32, Menus.GOLD, 2.0, true)
		draw_circle(at, 2.5, Menus.GOLD)
	var point := _on_plan(DivePlan.GOAL)
	draw_line(point + Vector2(0.0, 7.0), point + Vector2(0.0, 40.0), Color(Menus.GOLD, 0.6), 1.0, true)
	var font := get_theme_default_font()
	var width := font.get_string_size(DivePlan.GOAL_NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
	draw_string(font, point + Vector2(-width * 0.5, 56.0), DivePlan.GOAL_NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, Menus.GOLD)


func _guideline(samples: Array, start: float, color: Color) -> void:
	var points := PackedVector2Array()
	var travelled := 0.0
	for i in range(1, samples.size()):
		travelled += samples[i][0].distance_to(samples[i - 1][0])
		if travelled >= start:
			points.append(_on_plan(samples[i][0]))
	if points.size() > 1:
		draw_polyline(points, color, 1.5, true)


## `rows` is how many text rows above (negative) or below the passage the name sits.
func _label(text: String, at: Vector3, rows: float) -> void:
	var font := get_theme_default_font()
	var point := _on_plan(at)
	var end := point + Vector2(0.0, rows * LABEL_SIZE * 1.4)
	draw_line(point, end, Color(Menus.TEXT, 0.45), 1.0, true)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
	var x := clampf(end.x - width * 0.5, 4.0, size.x - width - 4.0)
	var y := end.y - 4.0 if rows < 0.0 else end.y + font.get_ascent(LABEL_SIZE) + 2.0
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, Menus.TEXT)


func _depth_marks(area: Rect2) -> void:
	var font := get_theme_default_font()
	var feet := 0
	while feet / FEET <= -_bounds.position.y:
		var y := _side.y + feet / FEET * _scale
		var from := _side.x + area.position.x * _scale
		draw_line(Vector2(from, y), Vector2(from + area.size.x * _scale, y),
			Color(0.45, 0.75, 0.8, 0.5) if feet == 0 else Color(Menus.TEXT, 0.12), 1.0)
		draw_string(font, Vector2(8.0, y + 4.0), "%d ft" % feet, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Menus.FAINT)
		feet += DEPTH_STEP_FEET


func _scale_bar() -> void:
	var font := get_theme_default_font()
	var length := 100.0 / FEET * _scale
	var from := Vector2(size.x - PAD - length, 24.0 if plan_only else 56.0)
	draw_line(from, from + Vector2(length, 0.0), Menus.TEXT, 2.0)
	draw_string(font, from + Vector2(0.0, 18.0), "100 ft", HORIZONTAL_ALIGNMENT_CENTER, length, 12, Menus.FAINT)
	draw_string(font, Vector2(PAD, size.y - 16.0), "Approximate. Never use it to plan a real dive.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Menus.FAINT)


func _where() -> void:
	var at := diver.global_position
	var nearest := ""
	var best := INF
	for place: String in CaveLayout.PLACES:
		var distance := at.distance_to(CaveLayout.PLACES[place][0])
		if distance < best:
			best = distance
			nearest = place
	var depth := maxf(diver.depth(), 0.0)
	draw_string(get_theme_default_font(), Vector2(PAD, 36.0),
		"Near the %s      Depth %.0f ft (%.1f m)      %s" % [nearest, depth * FEET, depth,
			"At the surface" if depth < 1.0 else "Shortest way out %.0f ft" % (way_out(at) * FEET)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Menus.GOLD)


## An arrowhead that points where the diver faces, in both views.
func _marker() -> void:
	var at := diver.global_position
	var facing := -diver.global_basis.z
	_arrow(_on_plan(at), _above(facing))
	_arrow(_on_side(at), Vector2(_above(facing).x, -facing.y))


func _arrow(at: Vector2, facing: Vector2) -> void:
	draw_arc(at, 15.0, 0.0, TAU, 40, Color(1.0, 0.35, 0.2), 1.5, true)
	# Looking almost straight along the line of sight leaves no direction to show.
	if facing.length() < 0.15:
		draw_circle(at, 4.5, Color(1.0, 0.35, 0.2))
		return
	var ahead := facing.normalized()
	var across := ahead.orthogonal()
	draw_colored_polygon([at + ahead * 10.0, at - ahead * 6.0 + across * 6.0,
		at - ahead * 3.0, at - ahead * 6.0 - across * 6.0], Color(1.0, 0.35, 0.2))


## Joins the passages into one network. Passages start and end at points they share.
func _link() -> void:
	for passage: String in _passages:
		var samples: Array = _passages[passage]
		var first := _routes.get_point_count()
		var joins := [_shared(samples[0][0]), _shared(samples[-1][0])]
		for i in samples.size():
			_routes.add_point(first + i, samples[i][0])
			if i > 0:
				_routes.connect_points(first + i - 1, first + i)
		var last := _routes.get_point_count() - 1
		for end in 2:
			if joins[end] >= 0:
				_routes.connect_points(joins[end], [first, last][end])


func _shared(at: Vector3) -> int:
	if _routes.get_point_count() == 0:
		return -1
	var id := _routes.get_closest_point(at)
	return id if _routes.get_point_position(id).distance_to(at) < 1.0 else -1


## Meters along the passages to the nearest opening.
func way_out(from: Vector3) -> float:
	var start := _routes.get_closest_point(from)
	var best := INF
	for opening: Vector3 in [CaveLayout.EAR, CaveLayout.EYE]:
		var path := _routes.get_point_path(start, _routes.get_closest_point(opening))
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		if not path.is_empty():
			best = minf(best, length)
	return best
