class_name CaveLayout
## Shape of the prototype cave. Depth is -y in meters, with the water surface at y = 0.
## Each point is [position, half-width, half-height]. Re-run tools/build_cave.gd after edits.

const START := Vector3(0, -6, 1)

const MAIN := [
	[Vector3(0, -6, 0), 5.0, 3.0],
	[Vector3(0, -7, -6), 4.5, 3.0],
	[Vector3(0, -9, -12), 2.5, 1.8],
	[Vector3(1, -13, -17), 1.8, 1.8],
	[Vector3(3, -17, -21), 1.7, 1.7],
	[Vector3(6, -19, -27), 2.5, 1.5],
	[Vector3(12, -20, -32), 3.5, 2.0],
	[Vector3(19, -20.5, -35), 1.8, 1.1],
	[Vector3(24, -21, -38), 1.2, 0.75],
	[Vector3(27, -21.2, -40), 0.8, 0.5],
	[Vector3(29, -21.4, -41.5), 0.72, 0.45],
	[Vector3(31, -21.3, -43), 0.9, 0.52],
	[Vector3(34, -21.5, -46), 2.0, 1.2],
	[Vector3(40, -23, -52), 6.0, 4.5],
	[Vector3(44, -25, -57), 6.0, 5.0],
]

## Side passage off the junction chamber that pinches out.
const DEAD_END := [
	[Vector3(12, -20, -32), 2.0, 1.5],
	[Vector3(10, -21, -39), 1.5, 1.0],
	[Vector3(6, -22, -45), 1.1, 0.8],
	[Vector3(3, -22.5, -49), 0.9, 0.6],
]

## Rock left standing: [bottom, top, radius].
const PILLARS := [
	[Vector3(-2.2, -10, -5), Vector3(-1.8, -3, -5.5), 0.5],
	[Vector3(13.5, -23, -31), Vector3(13, -17, -31.5), 0.45],
	[Vector3(39, -29, -54), Vector3(40, -17, -55), 0.9],
	[Vector3(45, -31, -53), Vector3(44.5, -25.5, -53.5), 1.3],
]


## Evenly spaced samples along a passage as Vector3 + half-width + half-height.
static func samples(points: Array, spacing := 0.3) -> Array:
	var out := []
	for i in points.size() - 1:
		var a = points[maxi(i - 1, 0)]
		var b = points[i]
		var c = points[i + 1]
		var d = points[mini(i + 2, points.size() - 1)]
		var steps := ceili((b[0] as Vector3).distance_to(c[0]) / spacing)
		for s in steps:
			var t := float(s) / steps
			out.append([
				(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t),
				lerpf(b[1], c[1], t),
				lerpf(b[2], c[2], t),
			])
	out.append(points[-1])
	return out
