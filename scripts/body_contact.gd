class_name BodyContact
extends RefCounted
## What tight rock feels like. Suit, gear and flesh give a few centimeters before the hard
## parts of the body touch. The more rock presses in, the more it drags.

const STIFFNESS := 900.0
const MAX_PRESS := 0.1
const GRIP := 0.75

## Total pressing force in newtons.
var load := 0.0
## 0 in open water, 1 when wedged.
var squeeze := 0.0
## Drag from the rock in newtons times speed: how hard the diver is scraping along.
var scrape := 0.0
## Average direction of the pressing rock, in world space.
var side := Vector3.ZERO

var _exclude: Array[RID] = []


func _init(bodies: Array) -> void:
	for body in bodies:
		_exclude.append(body.get_rid())


## Presses each part away from nearby rock. Each entry is [body, outline, [station z, ...]].
func press(parts: Array, delta: float) -> void:
	load = 0.0
	side = Vector3.ZERO
	for part in parts:
		var body: RigidBody3D = part[0]
		var outline: Vector3 = part[1]
		var space := body.get_world_3d().direct_space_state
		for z in part[2]:
			var from := body.global_transform * Vector3(0.0, 0.0, z)
			for i in 8:
				var angle := TAU * i / 8.0
				var local := Vector2(cos(angle), sin(angle))
				var tall := outline.y if local.y > 0.0 else outline.z
				var extent := 1.0 / Vector2(local.x / outline.x, local.y / tall).length()
				var direction := body.global_basis * Vector3(local.x, local.y, 0.0)
				var query := PhysicsRayQueryParameters3D.create(from, from + direction * extent)
				query.exclude = _exclude
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					continue
				var pressed := minf(extent - from.distance_to(hit.position), MAX_PRESS)
				var force: float = pressed * STIFFNESS / part[2].size()
				body.apply_force(-direction * force, from - body.global_position)
				load += force
				side += direction * force
	squeeze = lerpf(squeeze, clampf(load / 220.0, 0.0, 1.0), 1.0 - exp(-8.0 * delta))


## Friction against the pressing rock. Wriggling while pulling frees part of it.
func friction(velocity: Vector3, wriggling: bool) -> Vector3:
	var speed := velocity.length()
	var strength := load * GRIP * (0.6 if wriggling else 1.0)
	scrape = strength * speed
	return -velocity.normalized() * strength * tanh(speed / 0.06) if speed > 0.0001 else Vector3.ZERO
