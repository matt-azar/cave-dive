extends Node
## Rebreather and body checks on fast-forwarded dives, run without a window:
##   godot --headless --path . res://tests/test_rebreather.tscn

var failures := 0


func _ready() -> void:
	var good := _dive({})
	_check(good.ok and good.low > 0.6 and good.high < 1.5, "a sound unit holds PO2 (%.2f to %.2f)" % [good.low, good.high])
	_check(good.gas.oxygen.bar > 150.0 and good.body.co2 < 0.1, "60 minutes used %.0f bar of oxygen and %.0f bar of diluent" % [200.0 - good.gas.oxygen.bar, 200.0 - good.gas.diluent.bar])
	_check(good.body.cns < 0.6, "oxygen exposure is %.0f%%" % (good.body.cns * 100.0))
	_ends("oxygen valve shut", {"oxygen_shut": true}, "hypoxia", 2.0, 20.0)
	_ends("unit off", {"off": true}, "hypoxia", 2.0, 20.0)
	_ends("diluent valve shut", {"diluent_shut": true}, "drowning", 1.0, 8.0)
	_ends("two current-limited cells", {"limited": true}, "hyperoxia", 3.0, 45.0)
	_ends("scrubber missing", {"bypass": 1.0}, "co2", 1.0, 8.0)
	var gasping := _dive({"bypass": 0.14})
	_check(gasping.body.co2 > 0.35, "scrubber O-ring missing: breathless at %.0f breaths per minute" % gasping.body.breathing_rate())
	_ends("loop leak", {"leak": 0.25}, "drowning", 5.0, 20.0)
	_ends("bailed out and stayed", {"bailout": true}, "drowning", 15.0, 60.0)
	_flush()
	_prebreathe()
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1


func _ends(title: String, faults: Dictionary, cause: String, earliest: float, latest: float) -> void:
	var dive := _dive(faults)
	_check(dive.cause == cause and dive.minutes > earliest and dive.minutes < latest,
		"%s: %s after %.1f min" % [title, dive.cause if dive.cause else "nothing", dive.minutes])


## Down to 30 m in 3 minutes, 57 minutes there, with light finning and no reaction to trouble.
func _dive(faults: Dictionary) -> Dictionary:
	var gas := Rebreather.new()
	var body := DiverBody.new()
	gas.loop_oxygen = 4.2
	gas.loop_inert = 1.8
	gas.oxygen.open = not faults.has("oxygen_shut")
	gas.powered = not faults.has("off")
	gas.diluent.open = not faults.has("diluent_shut")
	gas.scrubber_bypass = faults.get("bypass", 0.0)
	gas.leak = faults.get("leak", 0.0)
	if faults.has("limited"):
		gas.cells[0].limit = 1.15
		gas.cells[1].limit = 1.12
	gas.set_bailout(faults.has("bailout"))
	var out := {"gas": gas, "body": body, "cause": "", "low": 9.0, "high": 0.0, "minutes": 0.0}
	body.blacked_out.connect(func(cause: String) -> void: out.cause = cause)
	var delta := 0.1
	for tick in 36000:
		var seconds := tick * delta
		body.step(delta, 0.25, 0.0, gas)
		gas.step(delta, minf(seconds / 6.0, 30.0), body.burn(), body.ventilation(), body.exertion)
		out.minutes = seconds / 60.0
		if not body.conscious:
			break
		if seconds > 60.0:
			out.low = minf(out.low, gas.po2())
			out.high = maxf(out.high, gas.po2())
	out.ok = body.conscious
	return out


func _flush() -> void:
	var gas := Rebreather.new()
	gas.automatic = false
	gas.loop_oxygen = 10.0
	gas.loop_inert = 14.0
	gas.add_diluent = true
	for i in 80:
		gas.step(0.1, 30.0, 0.8, 14.0, 0.2)
	_check(absf(gas.po2() - 0.84) < 0.12, "an 8 second diluent flush at 30 m lands near 0.84 (%.2f)" % gas.po2())


func _prebreathe() -> void:
	for fault in [0.0, 0.14, 1.0]:
		var gas := Rebreather.new()
		var body := DiverBody.new()
		gas.scrubber_bypass = fault
		for i in 3000:
			body.step(0.1, 0.0, 0.0, gas)
			gas.step(0.1, 0.0, body.burn(), body.ventilation(), 0.0)
		print("      5 minute prebreathe, bypass %.2f: CO2 %.2f, %.0f breaths per minute, PO2 %.2f" % [fault, body.co2, body.breathing_rate(), gas.po2()])
