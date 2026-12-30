class_name Buoyancy
extends RefCounted
## Gas in the wing and suit, tracked as liters at surface pressure (Boyle's law).
## A rebreather's loop volume stays constant, so breathing does not change buoyancy.
## Only depth and the inflate / vent buttons do.

const NEWTONS_PER_LITER := 9.81

## Gas volume, in liters at the current depth, that makes the diver neutral.
var neutral_volume := 10.0
## The over-pressure valve dumps anything above this volume.
var max_volume := 20.0

var _surface_liters := 0.0


static func pressure(depth: float) -> float:
	return 1.0 + maxf(depth, 0.0) / 10.0


func trim_at(depth: float) -> void:
	_surface_liters = neutral_volume * pressure(depth)


func volume(depth: float) -> float:
	return _surface_liters / pressure(depth)


## Adds (or removes, if negative) liters measured at the current depth.
func add(liters: float, depth: float) -> void:
	_surface_liters = clampf(volume(depth) + liters, 0.0, max_volume) * pressure(depth)


## Net upward force in newtons. Negative sinks.
func force(depth: float) -> float:
	return (volume(depth) - neutral_volume) * NEWTONS_PER_LITER
