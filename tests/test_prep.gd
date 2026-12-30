extends Node
## Surface start checks through the real main scene, run without a window:
##   godot --headless --fixed-fps 60 --quit-after 30000 --path . res://tests/test_prep.tscn

var failures := 0


func _ready() -> void:
	Engine.max_fps = 0
	for fault: String in PreDive.FAULTS:
		await _careful(fault)
	await _careless()
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame


func _start(fault: String) -> Node:
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	main.prep.complete_all()
	main.prep = PreDive.new(main.diver, main.view.lamps(), 1)
	main.prep.complete_all()
	main.prep.done.clear()
	main.prep.ticked.clear()
	for cylinder in main.prep.cylinders():
		cylinder.open = false
	main.prep.gas.powered = false
	main.dive_log.prep = main.prep
	main._panel.prep = main.prep
	if fault:
		main.prep.add_fault(fault)
	return main


## Does every step, and fixes what the instruments show rather than what the code knows.
func _careful(fault: String) -> void:
	var main := _start(fault)
	var prep: PreDive = main.prep
	prep.inspect_scrubber()
	if not prep.ring_seated:
		prep.seat_ring()
	if not prep.absorbent_fresh:
		prep.repack()
	for cylinder in prep.cylinders():
		prep.analyze(cylinder)
		var expected: float = {"Oxygen": 1.0, "Diluent": 0.21, "Bailout": 0.32}[cylinder.name]
		if absf(cylinder.oxygen - expected) > 0.02 or cylinder.psi() < (2500.0 if cylinder == prep.gas.bailout else 1000.0):
			prep.swap(cylinder)
	for direction: float in [-1.0, 1.0]:
		for attempt in 2:
			prep.set_mouthpiece(false)
			for i in 90:
				prep.pump(direction, 1.0 / 60.0)
				prep.step(1.0 / 60.0)
			var before := prep.loop_mbar
			prep.set_mouthpiece(true)
			for i in 60 * 9:
				prep.step(1.0 / 60.0)
			if absf(prep.loop_mbar) < absf(before) * 0.8:
				if direction < 0.0:
					prep.reseat_hoses()
				else:
					prep.replace_seal()
			else:
				break
	prep.set_mouthpiece(false)
	prep.set_power(true)
	if prep.gas.battery_volts() < 3.7:
		prep.replace_battery()
	if prep.gas.solenoid_worn:
		prep.replace_solenoid()
	for attempt in 2:
		prep.flush_oxygen()
		for i in 60 * 25:
			prep.step(1.0 / 60.0)
		if prep.gas.cells.any(func(c: Rebreather.Cell) -> bool: return c.millivolts() < 45.0):
			prep.replace_cells()
	prep.calibrate()
	for cylinder in prep.cylinders():
		prep.turn_valve(cylinder)
	prep.test_wing(0.1)
	for i in 3:
		prep.test_light(i)
		if prep.lamps[i].output() < prep.lamps[i].strength * 0.99:
			prep.new_batteries(i)
	prep.breathe_bailout()
	prep.prebreathing = true
	for i in 60 * 31:
		prep.step(1.0 / 60.0)
	prep.prebreathing = false
	var missed := PreDive.STEPS.filter(func(s: Array) -> bool: return not prep.done.has(s[0]))
	_check(prep.faults.is_empty() and missed.is_empty() and main.diver.body.conscious and absf(prep.gas.po2() - 0.7) < 0.25,
		"careful checks catch %s (PO2 %.2f%s)" % [fault, prep.gas.po2(), "" if missed.is_empty() else ", missed %s" % [missed]])
	main.free()


## Straight into the water with everything shut and off.
func _careless() -> void:
	var main := _start("")
	main._enter_water()
	main.set_process(false)
	await _wait(400)
	var log: DiveLog = main.dive_log
	_check(not main.diver.body.conscious, "entering with the unit off and valves shut ends in a blackout")
	var story := log.explain("hypoxia")
	print("      %s. %s" % story)
	for text in log.surface_mistakes().slice(0, 3):
		print("      ", text)
	for event in log.events.slice(-3):
		print("      ", event)
	main.free()
