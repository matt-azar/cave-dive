class_name CaveLayout
## Approximation of the first 800 ft of the Devil's system at Ginnie Springs, Florida.
## Sources, and what is invented, are listed in cave/SOURCES.md.
## Meters, with the water surface at y = 0. Inward is -Z.
## Each point is [position, half-width, half-height]. Run tools/build_cave.gd after edits.

const TITLE := "Devil's system, Ginnie Springs, Florida"

const START := Vector3(-5, -0.45, 0.6)
const START_LOOK := Vector3(5, -1.5, -0.6)
const EAR := Vector3(0, 0, 0)
const EYE := Vector3(-18, 0, 2)

## Shared points, so that passages meet exactly.
const GALLERY := [Vector3(1, -18.5, -16), 4.5, 4.0]
const BREAKDOWN := [Vector3(6, -25, -70), 2.8, 1.6]
const JUNCTION := [Vector3(12, -26, -93), 4.2, 2.4]
const HILL_400 := [Vector3(15, -27, -122), 2.0, 3.0]
const BONE_ROOM := [Vector3(44, -27.5, -136), 4.5, 2.4]
const REJOIN := [Vector3(36, -29, -243), 3.0, 2.3]

## Main line, from the Ear's surface inward.
const MAIN := [
	[Vector3(0, 0.4, 0), 3.2, 1.6],
	[Vector3(0, -3, 0), 2.4, 2.0],
	[Vector3(0, -8, -0.5), 1.6, 2.0],
	[Vector3(0, -13, -2), 1.6, 2.0],
	[Vector3(0, -16.5, -7), 2.6, 2.4],
	GALLERY,
	[Vector3(2, -20, -27), 3.4, 3.0],
	[Vector3(3, -22, -40), 3.0, 2.5],
	[Vector3(4, -23.5, -54), 3.2, 1.8],
	[Vector3(5, -24.6, -61), 2.4, 0.55], # The Lips
	[Vector3(5.3, -25, -65), 2.4, 0.5],
	BREAKDOWN,
	[Vector3(7, -25.3, -76.5), 0.66, 0.8], # The Keyhole
	[Vector3(7.5, -25.4, -79), 0.8, 0.9],
	[Vector3(9, -25.6, -84), 1.5, 0.75], # The Cornflakes
	[Vector3(10, -25.8, -87), 1.5, 0.75],
	JUNCTION,
	[Vector3(14, -26.5, -108), 2.2, 2.6],
	HILL_400,
	[Vector3(17, -27.5, -140), 1.8, 3.0],
	[Vector3(16, -28, -160), 1.8, 2.6],
	[Vector3(18, -28.5, -183), 2.0, 2.6],
	[Vector3(24, -29, -205), 2.2, 2.4],
	[Vector3(30, -29, -225), 2.4, 2.2],
	REJOIN,
	[Vector3(38, -29.2, -252), 2.4, 1.6],
	[Vector3(39, -29.4, -258), 1.2, 0.9], # The model ends here; the real cave goes on.
]

## Right line: Bone Room and Big Room, rejoining the main line.
const RIGHT := [
	JUNCTION,
	[Vector3(20, -26.5, -98), 1.7, 1.2],
	[Vector3(30, -27, -108), 1.6, 1.4],
	[Vector3(38, -27.5, -122), 2.4, 1.6],
	BONE_ROOM,
	[Vector3(50, -28, -150), 2.0, 1.5],
	[Vector3(54, -27.5, -162), 5.0, 3.6],
	[Vector3(57, -27.5, -180), 5.5, 4.0],
	[Vector3(56, -28, -200), 5.0, 3.6],
	[Vector3(52, -28.5, -214), 2.2, 1.6],
	[Vector3(44, -29, -230), 1.8, 1.4],
	REJOIN,
]

const WHITE_ROOM := [
	BONE_ROOM,
	[Vector3(49, -27.5, -132.5), 0.9, 0.5],
	[Vector3(51.5, -27.4, -130.4), 0.5, 0.24], # A squeeze: about 18 inches high.
	[Vector3(54.5, -27.2, -128.6), 0.5, 0.24],
	[Vector3(56.5, -27.2, -127.5), 0.9, 0.5],
	[Vector3(61, -27, -125), 3.0, 1.8],
]

const HILL := [
	HILL_400,
	[Vector3(8, -27.5, -128), 1.6, 1.6],
	[Vector3(0, -28, -136), 1.6, 1.5],
	[Vector3(-6, -28.5, -146), 1.6, 1.5],
	[Vector3(-9, -28.7, -152), 1.0, 0.8],
]

const KEYHOLE_BYPASS := [
	BREAKDOWN,
	[Vector3(3.6, -25.5, -74), 0.9, 0.7],
	[Vector3(3.8, -25.6, -80), 0.9, 0.7],
	[Vector3(9, -25.6, -84), 1.5, 0.75],
]

## The Eye: basin, 30 ft room, sloping bedding plane, 50 ft room, tight link to the Ear.
const EYE_PASSAGE := [
	[Vector3(-18, 0.4, 2), 3.2, 1.6],
	[Vector3(-18, -3, 2), 3.0, 2.2],
	[Vector3(-18, -5.6, 1), 1.2, 1.0],
	[Vector3(-17.5, -8.6, -3), 3.0, 1.3],
	[Vector3(-14, -12, -7), 1.8, 0.6],
	[Vector3(-10, -15.2, -11), 2.6, 1.3],
	[Vector3(-6, -16.5, -14), 0.8, 0.52],
	[Vector3(-3, -17.5, -15.5), 1.0, 0.7],
	GALLERY,
]

const SPRING_RUN := [
	[Vector3(-18, -0.2, 2), 2.6, 1.3],
	[Vector3(0, -0.2, 0), 2.6, 1.3],
]

## Outflow at each MAIN point. It splits where the Eye, bypass and right line branch off.
const MAIN_FLOW := [
	1.5, 1.5, 1.5, 1.5, 1.5, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 1.2, 1.2,
	2.0, 2.0, 2.0, 1.3, 1.3, 1.3, 1.3, 1.3, 1.3, 1.3, 2.0, 2.0, 2.0,
]

## Permanent lines: the gold main line starts 100 ft in. Branch lines start after a gap
## that the diver has to bridge with a jump spool.
const LINES := [
	["main", 32.0, Color(0.95, 0.68, 0.12)],
	["right", 6.0, Color(0.9, 0.9, 0.88)],
	["hill_400", 4.0, Color(0.9, 0.9, 0.88)],
	["white_room", 6.0, Color(0.9, 0.9, 0.88)],
]

## Every passage with its outflow in cubic meters per second.
const PASSAGES := {
	"main": [MAIN, 2.0],
	"right": [RIGHT, 0.7],
	"white_room": [WHITE_ROOM, 0.05],
	"hill_400": [HILL, 0.4],
	"keyhole_bypass": [KEYHOLE_BYPASS, 0.7],
	"eye": [EYE_PASSAGE, 0.5],
	"run": [SPRING_RUN, 0.0],
}

## Names on the map: [position, text rows above (negative) or below the passage].
const PLACES := {
	"Eye": [EYE, -2.5],
	"Ear": [EAR, 2.5],
	"Gallery": [Vector3(1, -18.5, -16), 3.0],
	"Lips": [Vector3(5, -24.6, -61), -2.0],
	"Keyhole": [Vector3(7, -25.3, -76.5), 2.0],
	"Cornflakes": [Vector3(9, -25.6, -84), -2.5],
	"Junction Room": [Vector3(12, -26, -93), 3.5],
	"Hill 400": [Vector3(0, -28, -136), -1.5],
	"Bone Room": [Vector3(44, -27.5, -136), -1.7],
	"White Room": [Vector3(61, -27, -125), 2.0],
	"Big Room": [Vector3(57, -27.5, -180), 2.5],
}

## Rock left standing: [bottom, top, radius].
const PILLARS := [
	[Vector3(4.6, -27, -70.5), Vector3(4.8, -25.3, -70.3), 0.7],
	[Vector3(7.8, -27, -71), Vector3(7.6, -25.6, -71.2), 0.6],
	[Vector3(16.6, -31, -196), Vector3(21.9, -24, -196.5), 0.5],
	[Vector3(59, -33, -186), Vector3(59.5, -28.5, -186), 1.4],
	[Vector3(42, -31, -139), Vector3(42.3, -28.3, -139), 0.9],
]


## Samples along a passage as [position, half-width, half-height].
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
