class_name CaveLines
extends Node3D
## Every guideline in the cave. The permanent ones have arrows that point to the exit and give
## the distance in feet. LineWork adds the lines the diver lays.

const TIE_SPACING := 3.5
const ARROW_FEET := 100
const FEET := 3.28084
const DIVER_LINE := Color(0.72, 0.72, 0.68)

var lines: Array[Line] = []


## A line runs from its exit end, ties[0], inward.
class Line:
	var title := ""
	var ties := PackedVector3Array()
	var arrows := PackedVector3Array()
	var color := Color.WHITE
	## Laid by the diver, so it can be reeled back in.
	var laid := false
	## Both ends tied off.
	var complete := true
	var starts_in_open_water := false
	## The line that this one starts from, and the one it ends on.
	var from: Line
	var to: Line
	var visual := MeshInstance3D.new()

	func length() -> float:
		var total := 0.0
		for i in ties.size() - 1:
			total += ties[i].distance_to(ties[i + 1])
		return total


func _ready() -> void:
	for line in CaveLayout.LINES:
		_lay(CaveLayout.samples(CaveLayout.PASSAGES[line[0]][0], 0.5), line[1], line[2], line[0])


func _lay(samples: Array, start: float, color: Color, passage: String) -> void:
	var arrows := passage == "main"
	var line := Line.new()
	line.title = "gold line" if arrows else "side line"
	line.color = color
	var ties := PackedVector3Array()
	var travelled := 0.0
	var next_tie := start
	var next_arrow := ceilf(start * FEET / ARROW_FEET) * ARROW_FEET
	for i in range(1, samples.size()):
		var here: Vector3 = samples[i][0]
		var step: Vector3 = here - samples[i - 1][0]
		travelled += step.length()
		if travelled < next_tie and i < samples.size() - 1:
			continue
		next_tie = travelled + TIE_SPACING
		var side := step.cross(Vector3.UP).normalized() * float(samples[i][1]) * 0.35
		ties.append(here + side + Vector3.DOWN * float(samples[i][2]) * 0.4)
		if arrows and travelled * FEET >= next_arrow and ties.size() > 1:
			line.arrows.append(ties[-1])
			_arrow(ties[-1], ties[-2], int(next_arrow))
			next_arrow += ARROW_FEET
	line.ties = ties
	add_line(line)


func add_line(line: Line) -> void:
	lines.append(line)
	add_child(line.visual)
	redraw(line)


func remove_line(line: Line) -> void:
	lines.erase(line)
	line.visual.queue_free()


func redraw(line: Line) -> void:
	line.visual.mesh = string_mesh(line.ties, line.color) if line.ties.size() > 1 else null


## The closest point on any line within reach: {line, index, point, exit}, or empty.
## open_only leaves out lines that do not lead to open water.
## exit is the direction along the line toward its exit end.
func nearest(at: Vector3, reach: float, skip: Line = null, open_only := false) -> Dictionary:
	var best := {}
	for line in lines:
		if line == skip or open_only and not reaches_open_water(line):
			continue
		for i in line.ties.size() - 1:
			var point := Geometry3D.get_closest_point_to_segment(at, line.ties[i], line.ties[i + 1])
			var distance := at.distance_to(point)
			if distance < reach:
				reach = distance
				best = {"line": line, "index": i, "point": point, "exit": (line.ties[i] - line.ties[i + 1]).normalized(), "distance": distance}
	return best


## True if this line leads to open water without a gap.
func reaches_open_water(line: Line, seen: Array[Line] = []) -> bool:
	if line == null or line in seen:
		return false
	seen.append(line)
	if line.starts_in_open_water or reaches_open_water(line.from, seen):
		return true
	for other in lines:
		if other.laid and other.to == line and reaches_open_water(other, seen):
			return true
	return false


static func string_mesh(ties: PackedVector3Array, color: Color, radius := 0.004) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	# Slight glow keeps a thin line readable at a distance.
	material.emission_enabled = true
	material.emission = color * 0.02
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ties.size() - 1:
		var along := (ties[i + 1] - ties[i]).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		for k in 5:
			var a := (side * cos(TAU * k / 5) + up * sin(TAU * k / 5))
			var b := (side * cos(TAU * (k + 1) / 5) + up * sin(TAU * (k + 1) / 5))
			for corner in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
				tool.set_normal(corner[0])
				tool.add_vertex(ties[i + corner[1]] + corner[0] * radius)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	return tool.commit()


func _arrow(at: Vector3, exit: Vector3, feet: int) -> void:
	var arrow := Node3D.new()
	add_child(arrow)
	arrow.look_at_from_position(at, exit)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.1, 0.13, 0.004)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.9, 0.85, 0.3)
	prism.material = material
	var body := MeshInstance3D.new()
	body.mesh = prism
	# Lie along the line with the point toward the exit and the faces to the sides.
	body.basis = Basis(Vector3.UP, Vector3.FORWARD, Vector3.RIGHT)
	arrow.add_child(body)
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = str(feet)
		label.font_size = 48
		label.pixel_size = 0.0007
		label.outline_size = 0
		label.modulate = Color.BLACK
		label.shaded = true
		label.double_sided = false
		label.position = Vector3(side * 0.004, 0.0, 0.03)
		label.rotation.y = side * PI / 2.0
		arrow.add_child(label)
