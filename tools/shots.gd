extends Node
## Saves pictures of set scenes for checking visuals without playing:
##   godot --fixed-fps 60 --path . res://tools/shots.tscn -- <output folder> [scene ...]

var main: Node3D
var diver: Diver


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args else "user://"
	var scenes := {
		"prep": _station.bind(""),
		"prep_scrubber": _station.bind("scrubber"),
		"prep_gases": _station.bind("gases"),
		"prep_negative": _station.bind("negative"),
		"prep_lights": _station.bind("lights"),
		"prep_calibrate": _station.bind("calibrate"),
		"handset": _handset,
		"stops": _stops,
		"prep_electronics": _station.bind("electronics"),
		"reel": _reel,
		"backup": _backup,
		"debrief": _debrief,
		"logger": _logger,
		"report": _report,
		"silt_trail": _silt_trail,
		"silt_out": _silt_out,
		"menu_backdrop": _menu_backdrop,
		"pause_map": _pause_map,
		"cave_start": _view.bind(Vector3(-5, -0.8, 0.6), Vector3(0, -2.5, 0)),
		"cave_run": _view.bind(Vector3(-9, -0.7, 0.8), Vector3(-18, -2, 2)),
		"cave_ear_up": _view.bind(Vector3(0, -11, -1.2), Vector3(0, 0, 0.3)),
		"cave_gallery": _view.bind(Vector3(1, -19, -18), Vector3(2, -21, -30)),
		"cave_cornflakes": _view.bind(Vector3(7.7, -25.3, -80), Vector3(9.2, -25.6, -85)),
		"cave_junction": _view.bind(Vector3(11, -25.8, -90), Vector3(14, -27, -100)),
		"cave_big_room": _view.bind(Vector3(54.5, -28, -165), Vector3(57, -30, -180)),
	}
	for title: String in scenes:
		if args.size() > 1 and not title in args.slice(1):
			continue
		main = load("res://main.tscn").instantiate()
		add_child(main)
		if not title.begins_with("prep"):
			main.prep.complete_all()
			main._enter_water()
			main.hud.help.visible = false
		main.set_process(false)
		diver = main.diver
		# Drawing is slow without a graphics card, so leave the cave out until the picture.
		get_viewport().disable_3d = true
		RenderingServer.render_loop_enabled = false
		await scenes[title].call()
		# Volumetric fog and lights need several frames to settle.
		RenderingServer.render_loop_enabled = true
		get_viewport().disable_3d = false
		for i in 12:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))
		print("saved ", title)
		main.free()
	get_tree().quit()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame


func _place(at: Vector3, toward: Vector3) -> void:
	diver.look_toward(toward)
	diver.place(Transform3D(diver.look_basis(), at))


func _view(at: Vector3, target: Vector3) -> void:
	_place(at, target - at)
	diver.freeze = true
	await _wait(1)


## Low over the Big Room floor, looking back at a trail left by flutter kicks.
func _silt_trail() -> void:
	var at: Vector3 = CaveLayout.RIGHT[7][0]
	_place(at + Vector3.DOWN * 2.6, Vector3.FORWARD)
	diver.kick = 1.0
	diver.fast = true
	await _wait(6)
	diver.kick = 0.0
	_place(diver.position + Vector3.UP * 0.6 + Vector3.FORWARD, Vector3(-0.25, -0.25, 1))
	await _wait(1.5)


func _silt_out() -> void:
	await _silt_trail()
	_place(main.silt._clouds[6].at + Vector3.BACK * 1.2, Vector3.FORWARD)
	await _wait(2)


func _station(id: String) -> void:
	main.prep.add_fault("no_ring")
	main.prep.add_fault("old_absorbent")
	main.prep.add_fault("dead_backup")
	main._panel.open_station(id)
	if id == "negative":
		main.prep.loop_mbar = -36.0
		main.prep.set_mouthpiece(true)
	if id == "electronics":
		main.prep.add_fault("weak_battery")
		main.prep.set_power(true)
	if id == "calibrate":
		main.prep.set_power(true)
		main.prep.flush_oxygen()
	if id == "lights":
		main.prep.test_light(0)
		main.prep.test_light(1)
		main.prep.test_light(2)
	await _wait(4)


func _handset() -> void:
	_place(CaveLayout.GALLERY[0], Vector3(0, -0.2, -1))
	main.hud.instruments.visible = true
	await _wait(3)


func _stops() -> void:
	_place(CaveLayout.GALLERY[0], Vector3(0, -0.2, -1))
	main.hud.instruments.visible = true
	await _wait(1)
	for i in 60 * 30:
		diver.deco.step(2.0, 28.0, 0.66)
	await _wait(3)


func _reel() -> void:
	_place(Vector3(0, -14, -2), Vector3(0, -0.3, -1))
	await _wait(1)
	var line := CaveLines.Line.new()
	line.laid = true
	line.ties = PackedVector3Array([diver.position + Vector3(-1, 0.5, -1.5)])
	main.line_work.reel = ["primary reel", 400.0]
	main.line_work.laying = line
	line.color = CaveLines.DIVER_LINE
	main.cave.lines.add_line(line)
	await _wait(0.5)


func _backup() -> void:
	_place(CaveLayout.GALLERY[0], Vector3(0, -0.2, -1))
	main.view.primary.on = false
	main.view.next_backup()
	await _wait(1)


func _debrief() -> void:
	_place(CaveLayout.GALLERY[0], Vector3(0, -0.2, -1))
	await _wait(1)
	main.prep.done.erase("prebreathe")
	diver.rebreather.oxygen.open = false
	diver.rebreather.loop_oxygen = 0.5
	diver.body._starved = 0.7
	diver.rebreather.loop_inert = 18.0
	await _wait(20)


func _logger() -> void:
	await _wait(0.1)
	_place(main.goal.handle() + Vector3(-0.6, 0.5, 1.7), Vector3(0.3, -0.35, -1))
	await _wait(1)


## The report after a short swim to the logger and back, told rather than swum.
func _report() -> void:
	var path := Autopilot.route(CaveLayout.MAIN.slice(1, 17) + CaveLayout.RIGHT.slice(1, 5))
	for i in range(0, path.size() * 2, 2):
		var at: Vector3 = path[i if i < path.size() else path.size() * 2 - 1 - i]
		_place(at, Vector3.FORWARD)
		await _wait(0.1)
		main.review._sample()
	main.goal.taken = true
	_place(CaveLayout.START, Vector3.FORWARD)
	await _wait(1)
	main._end_dive()
	await _wait(2)


## The start menu picture. Save it as menu/backdrop.jpg.
func _menu_backdrop() -> void:
	var at := Vector3(0.6, -17.6, -12.5)
	_place(at, Vector3(2, -20.5, -27) - at)
	await _wait(1)


## The pause menu with the diver in the White Room squeeze.
func _pause_map() -> void:
	_place(Vector3(52.5, -27.35, -129.8), Vector3(56, -27.2, -127.8) - Vector3(52.5, -27.35, -129.8))
	await _wait(0.5)
	main.menus._open()
	# Draw every frame, or waiting for frames would never end.
	OS.low_processor_usage_mode = false
