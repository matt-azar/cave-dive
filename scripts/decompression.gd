class_name Decompression
extends RefCounted
## Nitrogen stored in the body, and the stops needed before surfacing. This is the Buhlmann
## ZH-L16C model with gradient factors, the method most dive computers use.

## Half-time in minutes, then the a and b coefficients, for nitrogen.
const TISSUES := [
	[5.0, 1.1696, 0.5578], [8.0, 1.0, 0.6514], [12.5, 0.8618, 0.7222], [18.5, 0.7562, 0.7825],
	[27.0, 0.6200, 0.8126], [38.3, 0.5043, 0.8434], [54.3, 0.4410, 0.8693], [77.0, 0.4000, 0.8910],
	[109.0, 0.3750, 0.9092], [146.0, 0.3500, 0.9222], [187.0, 0.3295, 0.9319], [239.0, 0.3065, 0.9403],
	[305.0, 0.2835, 0.9477], [390.0, 0.2610, 0.9544], [498.0, 0.2480, 0.9602], [635.0, 0.2327, 0.9653],
]
const WATER_VAPOR := 0.0627
const STOP_STEP := 3.0
const ASCENT_RATE := 9.0
## Share of the allowed overpressure used at the deepest stop and at the surface.
var low_factor := 0.5
var high_factor := 0.8

## Nitrogen pressure in each tissue, in bar.
var loads: Array[float] = []
## Minutes left at this depth before stops are needed. 99 means plenty.
var no_stop_minutes := 99
## Depth of the next stop in meters, 0 when clear to surface.
var next_stop := 0.0
var next_stop_minutes := 0
## Minutes to reach the surface with every stop.
var minutes_to_surface := 0

var _first_stop := 0.0
var _plan_clock := 2.0


func _init() -> void:
	for tissue in TISSUES:
		loads.append((1.0 - WATER_VAPOR) * 0.79)


## nitrogen is its share of the breathed gas. Nothing changes while there is no gas.
func step(delta: float, depth: float, nitrogen: float) -> void:
	_expose(loads, (Buoyancy.pressure(depth) - WATER_VAPOR) * nitrogen, delta / 60.0)
	_plan_clock += delta
	if _plan_clock >= 2.0:
		_plan_clock = 0.0
		_plan(depth, nitrogen)


static func _expose(tissues: Array[float], inspired: float, minutes: float) -> void:
	for i in tissues.size():
		tissues[i] += (inspired - tissues[i]) * (1.0 - pow(2.0, -minutes / TISSUES[i][0]))


## Shallowest safe depth in meters for a share of the allowed overpressure.
static func _ceiling(tissues: Array[float], factor: float) -> float:
	var deepest := 0.0
	for i in tissues.size():
		var a: float = TISSUES[i][1]
		var b: float = TISSUES[i][2]
		var pressure := (tissues[i] - a * factor) / (factor / b - factor + 1.0)
		deepest = maxf(deepest, (pressure - 1.0) * 10.0)
	return deepest


func _factor_at(depth: float) -> float:
	return lerpf(high_factor, low_factor, clampf(depth / _first_stop, 0.0, 1.0)) if _first_stop > 0.0 else high_factor


## The depth the diver must not go above right now, in meters.
func ceiling() -> float:
	return _ceiling(loads, _factor_at(next_stop))


func stop_depth() -> float:
	return next_stop


func stop_minutes() -> int:
	return next_stop_minutes


## Overpressure in the worst tissue at the surface as a share of the limit. Above 1 is past it.
func surface_strain() -> float:
	var worst := 0.0
	for i in loads.size():
		var limit: float = TISSUES[i][1] + 1.0 / TISSUES[i][2]
		worst = maxf(worst, (loads[i] - 1.0) / (limit - 1.0))
	return worst


## Nitrogen share at a depth, assuming the unit holds PO2 as well as it can.
static func _planned_nitrogen(depth: float) -> float:
	var pressure := Buoyancy.pressure(depth)
	return 1.0 - clampf(minf(Rebreather.HIGH_SETPOINT, pressure * 0.95) / pressure, 0.21, 0.95)


func _plan(depth: float, nitrogen: float) -> void:
	no_stop_minutes = 99
	next_stop = 0.0
	next_stop_minutes = 0
	minutes_to_surface = ceili(depth / ASCENT_RATE)
	if _ceiling(loads, high_factor) <= 0.0:
		_first_stop = 0.0
		var ahead := loads.duplicate()
		for minute in 99:
			_expose(ahead, (Buoyancy.pressure(depth) - WATER_VAPOR) * nitrogen, 1.0)
			if _ceiling(ahead, high_factor) > 0.0:
				no_stop_minutes = minute
				break
		return
	no_stop_minutes = 0
	_first_stop = maxf(_first_stop, ceilf(_ceiling(loads, low_factor) / STOP_STEP) * STOP_STEP)
	var tissues := loads.duplicate()
	var at := _first_stop
	var total := 0
	while at > 0.0:
		var here := 0
		while _ceiling(tissues, _factor_at(at - STOP_STEP)) > at - STOP_STEP and here < 120:
			_expose(tissues, (Buoyancy.pressure(at) - WATER_VAPOR) * _planned_nitrogen(at), 1.0)
			here += 1
		if here > 0 and next_stop == 0.0:
			next_stop = at
			next_stop_minutes = here
		total += here
		at -= STOP_STEP
	minutes_to_surface += total
