class_name DiveLog
extends Node
## Watches the dive. It decides what is worrying the diver, writes down what went wrong and
## when, and explains a blackout by tracing it to its cause.

const SILTED_OUT := 1.6

var diver: Diver
var view: DiverView
var silt: Silt
var line_work: LineWork
var water: CaveWater
var prep: PreDive
var gear: GearWear
## [seconds, depth in feet, text]
var events: Array = []

## How the diver stands right now, for DiveReview.
var overhead := false
var silted := false
var has_line := false
## The line in view leads to open water without a gap.
var line_continuous := false

var _active := {}
var _overhead_time := 0.0


func _init(main: Node) -> void:
	diver = main.diver
	view = main.view
	silt = main.silt
	line_work = main.line_work
	water = main.water


func _ready() -> void:
	diver.rebreather.bailout_changed.connect(func(open: bool) -> void:
		note("Switched to bailout" if open else "Went back on the loop"))


func note(text: String) -> void:
	events.append([diver.rebreather.dive_seconds, maxi(roundi(diver.depth() * CaveLines.FEET), 0), text])


## Notes something once when it starts. It must clear before it is noted again.
func _once(key: String, happening: bool, text: String) -> void:
	if happening and not _active.has(key):
		_active[key] = true
		note(text)
	elif not happening:
		_active.erase(key)


func in_daylight() -> bool:
	return water.daylight_at(diver.eyes()) > 0.12


func _physics_process(delta: float) -> void:
	if not diver.body.conscious:
		return
	var gas := diver.rebreather
	var dark := view.beam() <= 0.0 and not in_daylight()
	silted = silt.at_face > SILTED_OUT
	overhead = diver.depth() > 5.0 and not in_daylight()
	var line := line_work.lines.nearest(diver.global_position, 8.0)
	# A line counts only if the diver can see it or hold it.
	var sight := 4.0 / maxf(silt.at_face, 0.3) if not dark else 0.0
	has_line = not line_work.held.is_empty() or not line.is_empty() and line.distance < sight
	_overhead_time = _overhead_time + delta if overhead else 0.0
	# Any line in view that leads out will do, even if another is closer.
	line_continuous = not line_work.lines.nearest(diver.global_position, minf(maxf(sight, 1.5), 8.0), null, true).is_empty() or line_work.laying != null and line_work.lines.reaches_open_water(line_work.laying)

	var worries := {
		"dark": 0.5 if dark else 0.0,
		"silt": 0.35 if silted else 0.0,
		"no line": 0.25 if overhead and not has_line else 0.0,
		"alarm": 0.35 if gas.alarm == 2 else 0.08 * gas.alarm,
		"stuck": 0.4 * diver.contact.squeeze,
		"bailout": 0.3 if gas.on_bailout else 0.0,
		"no gas": 0.8 if diver.body.breathless > 1.0 else 0.0,
	}
	# A hand on the line steadies the diver.
	if line_work.held:
		worries["line in hand"] = -0.25
	diver.body.worries = worries

	_once("dark", dark, "All lights out")
	_once("silt", silted, "Visibility lost in silt")
	_once("no line", _overhead_time > 5.0 and not has_line, "Lost sight of the line" if _overhead_time > 60.0 else "Entered the cave without a line")
	_once("gap", _overhead_time > 20.0 and has_line and not line_continuous, "On a line that does not lead to open water")
	_once("low", gas.po2() < 0.35 and not gas.on_bailout, "PO2 in the loop fell below 0.35")
	_once("high", gas.po2() > 1.6 and not gas.on_bailout, "PO2 in the loop rose above 1.6")
	_once("co2", diver.body.co2 > 0.35, "Breathing hard from carbon dioxide")
	_once("water", gas.water > 1.0, "Water in the loop")
	_once("breathless", diver.body.breathless > 2.0, "Nothing to breathe")
	_once("ceiling", diver.depth() < diver.deco.ceiling() - 0.5, "Went above the stop depth")
	_once("stops", diver.deco.next_stop > 0.0, "Stayed long enough to need decompression stops")
	_once("diluent stuck", gas.diluent_stuck, "The loop kept filling by itself")
	_once("battery", not gas.powered and gas.battery <= 0.0, "The handset went dark")
	_once("bailout low", gas.bailout.bar < Rebreather.RESERVE_BAR and gas.on_bailout, "Bailout gas nearly gone")


## What happened, as [headline, explanation].
func explain(cause: String) -> Array:
	var gas := diver.rebreather
	match cause:
		"hypoxia":
			var why := "The PO2 fell and nothing replaced the oxygen you burned."
			if gas.solenoid_stuck == "shut":
				why = "The solenoid stuck shut. You could have added oxygen by hand."
			elif gas.battery <= 0.0:
				why = "The battery died, so nothing added oxygen or warned you."
			elif not gas.powered:
				why = "The electronics were off, so nothing added oxygen or warned you."
			elif not gas.oxygen.open:
				why = "The oxygen valve rolled shut against the rock, and nobody opened it again." if gear.has_failed("valve") else "The oxygen valve was shut. The solenoid clicked, but no oxygen came."
			elif not gas.oxygen.delivers():
				why = "The oxygen cylinder ran empty."
			elif not gas.automatic:
				why = "Manual oxygen control was on, and too little was added."
			return ["You passed out from low oxygen", why + " Low oxygen gives no warning you can feel. Only the PO2 display shows it."]
		"hyperoxia":
			var why := "PO2 stayed too high for too long."
			if gas.solenoid_stuck == "open":
				why = "The solenoid stuck open and kept adding oxygen. Shutting the oxygen valve would have stopped it."
			elif gas.diluent.oxygen > 0.3:
				why = "The diluent held %d%% oxygen, too rich for this depth." % roundi(gas.diluent.oxygen * 100.0)
			elif gas.cells.any(func(c: Rebreather.Cell) -> bool: return c.limit < 2.0):
				why = "Worn cells read low, so the unit kept adding oxygen while the true PO2 climbed."
			elif not prep.done.has("calibrate"):
				why = "The cells were never calibrated, so the PO2 you read was wrong."
			return ["You had an oxygen seizure", why]
		"co2":
			var why := "Carbon dioxide built up faster than you could breathe it out."
			if gas.water > 1.0:
				why = "Water reached the scrubber, and it stopped absorbing carbon dioxide."
			elif gas.scrubber_bypass > 0.0:
				why = "Exhaled gas slipped past the scrubber because its O-ring was missing."
			elif gas.scrubber_fraction() > 0.85:
				why = "The scrubber was used up and let carbon dioxide through."
			return ["You passed out from carbon dioxide", why + " Switching to bailout at the first heavy breathing would have stopped it."]
	var why := "There was nothing left to breathe."
	if gas.on_bailout:
		why = "The bailout valve was shut." if not gas.bailout.open else "The bailout cylinder ran out."
	elif gas.water >= Rebreather.FLOODED:
		why = "The loop flooded, and you stayed on it." + (" A hose had worked loose on the rock." if gear.has_failed("hose") else "")
	elif not gas.diluent.open:
		why = "The diluent valve was shut. As you went down, the loop shrank until there was no breath left in it."
	elif not gas.diluent.delivers():
		why = "The diluent ran out, so nothing refilled the loop."
	return ["You drowned", why]


## Failures that began during the dive. See GearWear.failures.
var failures: Array:
	get:
		return gear.failures


## [headline, explanation] if the diver surfaced with stops skipped, or an empty array.
func decompression_result() -> Array:
	var strain := diver.deco.surface_strain()
	if strain <= diver.deco.high_factor + 0.05:
		return []
	var owed := "You surfaced with %d minutes of decompression left to do." % maxi(diver.deco.minutes_to_surface, 1)
	if strain > 1.0:
		return ["You have decompression sickness", owed + " Within the hour your legs go numb. You need a chamber."]
	return ["You surfaced too early", owed + " Your shoulder aches tonight. You were lucky."]


## Checks that were skipped and mattered, or were marked done without being done.
func surface_mistakes() -> Array[String]:
	var out: Array[String] = []
	for id in prep.faults:
		out.append("%s Step: %s." % [PreDive.FAULTS[id][1], PreDive.title(PreDive.FAULTS[id][0]).to_lower()])
	var skipped := PreDive.STEPS.filter(func(s: Array) -> bool: return not prep.done.has(s[0]))
	for step in skipped:
		out.append("%s: %s." % [step[1], "marked done, but never done" if prep.ticked.has(step[0]) else "skipped"])
	return out
