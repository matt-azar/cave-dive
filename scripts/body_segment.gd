class_name BodySegment
extends RigidBody3D
## One bendable part of the diver behind the chest: the hips and thighs, or the shins and fins.
## Its origin is the middle of the part. The joint to the part in front is at -Z.

## Fraction of the whole diver's drag and lift that this part takes.
var share := 0.0
## Soft outline used by BodyContact: half-width, height above and depth below the center line.
var outline := Vector3.ZERO
## Distance from the center to the joint in front.
var reach := 0.0


func setup(part_mass: float, part_inertia: Vector3, part_share: float, part_reach: float, part_outline: Vector3) -> void:
	mass = part_mass
	inertia = part_inertia
	share = part_share
	reach = part_reach
	outline = part_outline
	top_level = true
	configure(self)


## Settings shared by every part of the diver.
static func configure(body: RigidBody3D) -> void:
	body.gravity_scale = 0.0
	body.can_sleep = false
	body.continuous_cd = true
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var material := PhysicsMaterial.new()
	material.friction = 0.25
	body.physics_material_override = material


## Adds a capsule that lies along the body.
static func add_capsule(body: RigidBody3D, at: Vector3, radius: float, length: float) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = length
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	collider.rotation.x = PI / 2.0
	body.add_child(collider)
