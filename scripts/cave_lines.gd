class_name CaveLines
extends Node3D
## The permanent guidelines, with arrows that point to the exit and give the distance in feet.

const TIE_SPACING := 3.5
const ARROW_FEET := 100
const FEET := 3.28084


func _ready() -> void:
	for line in CaveLayout.LINES:
		_lay(CaveLayout.samples(CaveLayout.PASSAGES[line[0]][0], 0.5), line[1], line[2], line[0] == "main")


func _lay(samples: Array, start: float, color: Color, arrows: bool) -> void:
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
			_arrow(ties[-1], ties[-2], int(next_arrow))
			next_arrow += ARROW_FEET
	_string(ties, color)


func _string(ties: PackedVector3Array, color: Color) -> void:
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
				tool.add_vertex(ties[i + corner[1]] + corner[0] * 0.004)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	add_child(mesh)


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
