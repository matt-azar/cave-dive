class_name CaveFlow
extends RefCounted
## Spring outflow. Speed is volume flow divided by passage area, so it is gentle in rooms
## and strong in restrictions, and slower close to the rock.

const BUCKET := 8.0
const MAX_SPEED := 0.65

var _buckets := {}


func _init() -> void:
	for key in CaveLayout.PASSAGES:
		var points: Array = CaveLayout.PASSAGES[key][0]
		var volume: float = CaveLayout.PASSAGES[key][1]
		if volume <= 0.0:
			continue
		var samples := CaveLayout.samples(points, 0.8)
		for i in range(1, samples.size()):
			var here: Vector3 = samples[i][0]
			var out: Vector3 = (samples[i - 1][0] - here).normalized()
			var w: float = samples[i][1]
			var h: float = lerpf(samples[i][2], w, absf(out.y))
			var q := volume
			if key == "main":
				q = _main_volume(points, here)
			var speed := minf(q / (PI * w * h), MAX_SPEED)
			_store([here, Vector3(w, samples[i][2], w), out * speed])


func _main_volume(points: Array, at: Vector3) -> float:
	var best := 0
	for i in points.size():
		if at.distance_squared_to(points[i][0]) < at.distance_squared_to(points[best][0]):
			best = i
	return CaveLayout.MAIN_FLOW[best]


func _store(sample: Array) -> void:
	var low := Vector3i(((sample[0] - sample[1] * 1.3) / BUCKET).floor())
	var high := Vector3i(((sample[0] + sample[1] * 1.3) / BUCKET).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				_buckets.get_or_add(Vector3i(x, y, z), []).append(sample)


func at(position: Vector3) -> Vector3:
	var total := Vector3.ZERO
	var weights := 0.0
	for sample in _buckets.get(Vector3i((position / BUCKET).floor()), []):
		var r: float = ((position - sample[0]) / sample[1]).length_squared()
		if r < 1.6:
			var weight := (1.6 - r) * (1.6 - r)
			total += sample[2] * (weight * clampf(1.25 - 0.8 * r, 0.25, 1.25))
			weights += weight
	return total / weights if weights > 0.0 else Vector3.ZERO
