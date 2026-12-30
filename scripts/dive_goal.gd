class_name DiveGoal
extends Node3D
## The water logger on its stake in the Bone Room. Freeing it takes both hands for a while,
## so the diver can't hold the handset, and has to hover still over a silty floor.

signal taken_up

const WORK_SECONDS := 14.0
const REACH := 1.5

var diver: Diver
## Set by the player: hands on the clips.
var working := false
## How far the clips are undone, 0 to 1. It stays where it was if the diver drifts off.
var progress := 0.0
var taken := false

var _logger := Node3D.new()


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	position = DivePlan.GOAL
	_build()
	await get_tree().physics_frame
	var query := PhysicsRayQueryParameters3D.create(DivePlan.GOAL, DivePlan.GOAL + Vector3.DOWN * 8.0)
	query.exclude = diver.body_rids()
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit:
		position = floor_hit.position


## Where the hands have to be.
func handle() -> Vector3:
	return global_position + Vector3.UP * 0.6


func in_reach() -> bool:
	return not taken and (diver.global_transform * LineWork.HAND).distance_to(handle()) < REACH


## True while both hands are on the logger.
func busy() -> bool:
	return working and in_reach()


func prompt() -> String:
	if not in_reach():
		return ""
	if busy():
		return "Undoing the clips  %d%%" % roundi(progress * 100.0)
	return "Hold R   %s the water logger" % ("Unclip" if progress == 0.0 else "Finish unclipping")


func _physics_process(delta: float) -> void:
	if not busy() or not diver.body.conscious:
		return
	progress = minf(progress + delta / WORK_SECONDS, 1.0)
	if progress >= 1.0:
		taken = true
		_logger.visible = false
		taken_up.emit()


func _build() -> void:
	var steel := _paint(Color(0.45, 0.47, 0.48), 0.4)
	_rod(self, 0.008, 0.75, Vector3(0, 0.33, 0), steel)
	add_child(_logger)
	_rod(_logger, 0.045, 0.3, Vector3(0.055, 0.58, 0), _paint(Color(0.2, 0.32, 0.36), 0.6))
	for y: float in [0.43, 0.73]:
		_rod(_logger, 0.05, 0.035, Vector3(0.055, y, 0), _paint(Color(0.1, 0.1, 0.11), 0.7))
	for y: float in [0.5, 0.66]:
		_rod(_logger, 0.053, 0.012, Vector3(0.05, y, 0), _paint(Color(0.9, 0.35, 0.05), 0.6))
	var tag := MeshInstance3D.new()
	var card := BoxMesh.new()
	card.size = Vector3(0.1, 0.07, 0.003)
	card.material = _paint(Color(0.95, 0.75, 0.1), 0.6)
	tag.mesh = card
	tag.position = Vector3(-0.04, 0.72, 0.03)
	tag.rotation = Vector3(0.1, 0.5, 0.2)
	_logger.add_child(tag)


func _rod(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	parent.add_child(visual)


func _paint(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
