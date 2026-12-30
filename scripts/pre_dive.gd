class_name PreDive
extends RefCounted
## Preparing the unit at the surface. Nothing here says pass or fail. Each step only changes
## the real rebreather, cylinders and lights, and the diver judges what the instruments show.
##
## STEPS is the procedure. Reorder or edit it freely: each id picks a station in PrepPanel.
## It follows docs/references/rebreather-checks.md with the waiting times shortened.

const STEPS := [
	["scrubber", "Pack and close the scrubber"],
	["gases", "Analyze gases, read pressures"],
	["negative", "Negative pressure test"],
	["positive", "Positive pressure test"],
	["electronics", "Electronics on, battery and cells"],
	["calibrate", "Calibrate cells in oxygen"],
	["valves", "Open the cylinder valves"],
	["wing", "Don the unit, test wing and gas buttons"],
	["lights", "Test primary and both backup lights"],
	["bailout", "Breathe from the bailout regulator"],
	["prebreathe", "Prebreathe 5 minutes, watch PO2"],
]

## What can be wrong with the gear today, the step that catches it, and what it is.
const FAULTS := {
	"no_ring": ["scrubber", "The scrubber's O-ring was missing, so exhaled gas slipped past the absorbent."],
	"old_absorbent": ["scrubber", "The scrubber still held absorbent from earlier dives and was nearly used up."],
	"rich_diluent": ["gases", "The diluent cylinder was labeled air but held 50% oxygen, too rich for this depth."],
	"low_oxygen": ["gases", "The oxygen cylinder was nearly empty before the dive."],
	"low_bailout": ["gases", "The bailout cylinder was not full."],
	"loose_hose": ["negative", "A loop hose was not seated and let water in."],
	"torn_seal": ["positive", "A counterlung seal was torn and let water in."],
	"old_cells": ["calibrate", "Two oxygen cells were worn out and could not read high PO2. The unit kept adding oxygen."],
	"sticky_solenoid": ["electronics", "The oxygen solenoid was already sticking at the surface."],
	"weak_battery": ["electronics", "The unit's battery was nearly flat."],
	"dead_backup": ["lights", "The first backup light had a flat battery."],
	"weak_primary": ["lights", "The primary light started with a nearly flat battery."],
}
## A loop test takes this long to judge, in seconds. The real one takes minutes.
const TEST_SECONDS := 8.0
## Prebreathing runs this much faster than real time.
const PREBREATHE_SPEED := 10.0
const PREBREATHE_SECONDS := 300.0

var diver: Diver
var gas: Rebreather
var lamps: Array[DiveLight]
var faults: Array[String] = []
## Steps really carried out, and steps the diver checked off. They need not match.
var done := {}
var ticked := {}

var ring_seated := true
var absorbent_fresh := true
## Pressure in the closed loop compared with the air around it, in millibar.
var loop_mbar := 0.0
var mouthpiece_closed := false
var prebreathed := 0.0
var prebreathing := false
var analyzed := ""
## The diver took a unit that someone else had checked.
var handed_over := false

var _held := {"negative": 0.0, "positive": 0.0}
var _pumping := false
var _opened := {}


func _init(target: Diver, lights: Array[DiveLight], fault_seed := -1) -> void:
	diver = target
	gas = diver.rebreather
	lamps = lights
	for cylinder in cylinders():
		cylinder.open = false
	gas.powered = false
	for lamp in lamps:
		lamp.on = false
	var rng := RandomNumberGenerator.new()
	if fault_seed >= 0:
		rng.seed = fault_seed
	else:
		rng.randomize()
	for cell in gas.cells:
		cell.gain = rng.randf_range(0.88, 1.12)
	var pool := FAULTS.keys()
	for i in rng.randi_range(1, 2):
		add_fault(pool.pop_at(rng.randi_range(0, pool.size() - 1)))


func cylinders() -> Array[Cylinder]:
	return [gas.oxygen, gas.diluent, gas.bailout]


func add_fault(id: String) -> void:
	faults.append(id)
	match id:
		"no_ring":
			ring_seated = false
			gas.scrubber_bypass = 0.14
		"old_absorbent":
			absorbent_fresh = false
			gas.scrubber_used = Rebreather.SCRUBBER_LIFE * 0.93
		"rich_diluent":
			gas.diluent.oxygen = 0.5
		"low_oxygen":
			gas.oxygen.bar = 24.0
		"low_bailout":
			gas.bailout.bar = 55.0
		"loose_hose", "torn_seal":
			gas.leak += 0.15
		"old_cells":
			gas.cells[0].limit = 1.12
			gas.cells[2].limit = 1.08
		"sticky_solenoid":
			gas.solenoid_worn = true
		"weak_battery":
			gas.battery = 11.0
		"dead_backup":
			lamps[1].minutes = 0.0
		"weak_primary":
			lamps[0].minutes = 9.0


func _fix(id: String) -> void:
	faults.erase(id)


func seat_ring() -> void:
	ring_seated = true
	gas.scrubber_bypass = 0.0
	_fix("no_ring")


func repack() -> void:
	absorbent_fresh = true
	gas.scrubber_used = 0.0
	_fix("old_absorbent")


func inspect_scrubber() -> void:
	done["scrubber"] = true


func analyze(cylinder: Cylinder) -> void:
	analyzed = cylinder.name
	_opened[cylinder.name] = true
	if _opened.size() == 3:
		done["gases"] = true


## Swaps a cylinder for a full one with the right gas.
func swap(cylinder: Cylinder) -> void:
	var fresh := {"Oxygen": [1.0, 200.0, "low_oxygen"], "Diluent": [0.21, 200.0, "rich_diluent"], "Bailout": [0.32, 207.0, "low_bailout"]}
	cylinder.oxygen = fresh[cylinder.name][0]
	cylinder.bar = fresh[cylinder.name][1]
	analyzed = ""
	_fix(fresh[cylinder.name][2])


func set_mouthpiece(closed: bool) -> void:
	mouthpiece_closed = closed
	_held = {"negative": 0.0, "positive": 0.0}


## Sucks the loop down (-1) or blows it full (1) through the open mouthpiece. Close it to hold.
func pump(direction: float, delta: float) -> void:
	if mouthpiece_closed:
		return
	_pumping = true
	loop_mbar = clampf(loop_mbar + direction * 45.0 * delta, -40.0, 40.0)


func reseat_hoses() -> void:
	if "loose_hose" in faults:
		gas.leak -= 0.15
	loop_mbar = 0.0
	_fix("loose_hose")


func replace_seal() -> void:
	if "torn_seal" in faults:
		gas.leak -= 0.15
	loop_mbar = 0.0
	_fix("torn_seal")


func set_power(on: bool) -> void:
	gas.powered = on
	if on:
		done["electronics"] = true


func replace_solenoid() -> void:
	gas.solenoid_worn = false
	_fix("sticky_solenoid")


func replace_battery() -> void:
	gas.battery = 600.0
	_fix("weak_battery")


func flush_oxygen() -> void:
	# The flush opens the oxygen valve only for a moment, so the valve is still shut after it.
	var was_open := gas.oxygen.open
	gas.oxygen.open = true
	gas.flush_with_oxygen()
	gas.oxygen.open = was_open


func calibrate() -> void:
	for cell in gas.cells:
		cell.calibrate(gas.po2())
	done["calibrate"] = true


func replace_cells() -> void:
	for cell in gas.cells:
		cell.limit = 9.0
		cell.gain = 1.06
	done.erase("calibrate")
	_fix("old_cells")


func turn_valve(cylinder: Cylinder) -> void:
	gas.turn_valve(cylinder, not cylinder.open)
	if cylinders().all(func(c: Cylinder) -> bool: return c.open):
		done["valves"] = true


func test_wing(delta: float) -> bool:
	done["wing"] = true
	return gas.diluent.take(1.6 * delta) > 0.0


func test_light(index: int) -> void:
	lamps[index].on = not lamps[index].on
	_opened["light%d" % index] = true
	if _opened.has("light0") and _opened.has("light1") and _opened.has("light2"):
		done["lights"] = true


func new_batteries(index: int) -> void:
	lamps[index].minutes = 180.0 if index == 0 else 240.0
	_fix("weak_primary" if index == 0 else "dead_backup")


func breathe_bailout() -> bool:
	done["bailout"] = true
	return gas.bailout.take(2.0) > 0.0


## Runs the unit while the diver stands at the surface.
func step(delta: float) -> void:
	if not mouthpiece_closed:
		if not _pumping:
			loop_mbar *= exp(-delta / 1.2)
		_pumping = false
	elif loop_mbar < 0.0:
		loop_mbar *= exp(-delta / (12.0 if "loose_hose" in faults else 900.0))
		_hold("negative", delta)
	elif loop_mbar > 0.0:
		loop_mbar *= exp(-delta / (12.0 if "torn_seal" in faults else 900.0))
		_hold("positive", delta)
	if prebreathing:
		for i in int(PREBREATHE_SPEED):
			diver.body.step(delta, 0.0, 0.0, gas)
			gas.step(delta, 0.0, diver.body.burn(), diver.body.ventilation(), 0.0)
		prebreathed += delta * PREBREATHE_SPEED
		if prebreathed >= PREBREATHE_SECONDS:
			done["prebreathe"] = true
	else:
		gas.step(delta, 0.0, 0.0, 0.0, 0.0)


func _hold(test: String, delta: float) -> void:
	if absf(loop_mbar) < 5.0:
		return
	_held[test] += delta
	if _held[test] >= TEST_SECONDS:
		done[test] = true


func hold_seconds(test: String) -> float:
	return _held[test]


## Everything done and every fault fixed, for diving without the checks.
func complete_all() -> void:
	handed_over = true
	for id: String in faults.duplicate():
		match FAULTS[id][0]:
			"scrubber":
				seat_ring()
				repack()
			"gases":
				for cylinder in cylinders():
					swap(cylinder)
			"negative":
				reseat_hoses()
			"positive":
				replace_seal()
			"electronics":
				replace_solenoid()
				replace_battery()
			"calibrate":
				replace_cells()
			"lights":
				new_batteries(0)
				new_batteries(1)
	for cylinder in cylinders():
		cylinder.open = true
	gas.powered = true
	for cell in gas.cells:
		cell.gain = 1.0
	gas.loop_oxygen = Rebreather.LOOP_NORMAL * 0.7
	gas.loop_inert = Rebreather.LOOP_NORMAL * 0.3
	for cell in gas.cells:
		cell.follow(0.7, 100.0)
	for step_info in STEPS:
		done[step_info[0]] = true
		ticked[step_info[0]] = true


## Closing touches before the water: lights and mouthpiece as the diver would have them.
func enter_water() -> void:
	prebreathing = false
	mouthpiece_closed = false
	for lamp in lamps:
		lamp.on = false
	lamps[0].on = true


static func title(id: String) -> String:
	for entry in STEPS:
		if entry[0] == id:
			return entry[1]
	return id
