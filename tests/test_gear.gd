extends Node
## Failures that begin mid-dive, and turning valves with the keys, run without a window:
##   godot --headless --fixed-fps 60 --quit-after 20000 --path . res://tests/test_gear.tscn

var failures := 0
var main: Node
var gear: GearWear
var gas: Rebreather


func _ready() -> void:
	Engine.max_fps = 0
	_dive()
	await _wait(2)
	_check(gear.failures.is_empty(), "nothing fails on its own")

	# Pressed against rock overhead while moving.
	gear.valve_wear = gear.valve_limit + 0.1
	main.diver.contact.load = 100.0
	main.diver.contact.squeeze = 0.8
	main.diver.contact.side = Vector3.UP
	gear._scrape(1.0 / 60.0, gas)
	_check(not gas.oxygen.open and gear.has_failed("valve"), "scraping the ceiling rolls the oxygen valve shut")
	await _press("oxygen_valve", 2.0)
	_check(gas.oxygen.open, "holding 1 opens it again")
	await _press("diluent_valve", 0.5)
	_check(gas.diluent.open, "a short press turns nothing")

	gear.silt_wear = gear.silt_limit
	main.silt.at_face = 5.0
	gear._grit(0.1, gas)
	main.diver.rebreather.diluent.bar = 150.0
	await _wait(5)
	var running := gas.diluent.bar
	await _press("diluent_valve", 2.0)
	var shut := gas.diluent.bar
	await _wait(5)
	_check(running < 149.0 and is_equal_approx(gas.diluent.bar, shut), "grit jams the diluent valve open until its cylinder is shut")

	main.diver.bump = 0.8
	gear._last_bump = 0.0
	gear.light_wear = gear.light_limit
	gear._knock()
	_check(main.view.primary.output() == 0.0, "a hard knock kills the primary light")

	gas.solenoid_worn = true
	gas.dive_seconds = gear.solenoid_limit + 1.0
	gas.battery = 0.01
	await _wait(3)
	_check(gas.solenoid_stuck != "" and not gas.powered and gear.has_failed("battery"), "a worn solenoid and a weak battery fail later")
	for failure in main.dive_log.failures:
		print("      %s. %s %s" % failure.slice(1))

	for i in 80 * 30:
		main.diver.deco.step(2.0, 28.0, 0.66)
	print("      ", main.dive_log.decompression_result())
	_check(main.dive_log.decompression_result().size() == 2, "surfacing past the limit has a result")
	for cause in ["hypoxia", "hyperoxia", "co2", "drowning"]:
		main.dive_log.explain(cause)
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _dive() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	get_tree().paused = false
	main.prep.complete_all()
	main._enter_water()
	gear = main.gear
	gas = main.diver.rebreather
	main.diver.place(Transform3D(Basis.IDENTITY, CaveLayout.GALLERY[0]))


func _press(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	await _wait(0.1)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1
