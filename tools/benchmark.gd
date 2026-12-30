extends Node
## Measures frame times at fixed places in the cave, then the cost of each effect:
##   godot --path . res://tools/benchmark.tscn
## Add -- quick to measure only the surface and the gallery, in about 10 seconds.
## Add no_vsync or vsync after -- to compare against the game's own mailbox mode.
## It does not capture the mouse, and closes by itself after about 40 seconds.

const PLACES := {
	"surface": [Vector3(-5, -0.8, 0.6), Vector3(0, -2.5, 0)],
	"inside the Ear": [Vector3(0, -11, -1.2), Vector3(0, -17, -8)],
	"gallery": [Vector3(0.3, -17.3, -8), Vector3(2, -20, -27)],
	"Lips": [Vector3(4, -23.8, -55), Vector3(5.2, -24.8, -63)],
	"White Room squeeze": [Vector3(52.5, -27.35, -129.8), Vector3(56, -27.2, -127.8)],
	"Big Room": [Vector3(54.5, -27, -165), Vector3(57, -28.5, -185)],
}

var game: Node


func _ready() -> void:
	game = load("res://main.tscn").instantiate()
	add_child(game)
	game.prep.complete_all()
	game._enter_water()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.set_process_unhandled_input(false)
	# Hold the resolution still, so that the effects can be compared.
	for child in game.get_children():
		if child is Graphics:
			child.set_process(false)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("window %s, 3D scale %.2f" % [get_window().size, get_viewport().scaling_3d_scale])
	print("%-22s %6s %8s %8s %8s %9s %9s" % ["", "fps", "worst ms", "gpu ms", "draw ms", "script ms", "physics ms"])
	if "no_vsync" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	elif "vsync" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var quick := "quick" in OS.get_cmdline_user_args()
	print("display %s, v-sync mode %d, cap %d" % [DisplayServer.get_name(), DisplayServer.window_get_vsync_mode(), Engine.max_fps])
	for place: String in ["surface", "gallery"] if quick else PLACES.keys():
		_go(place)
		await _measure(place, 3.0)
	if quick:
		get_tree().quit()
		return
	_go("gallery")
	var world: Environment = get_viewport().world_3d.environment
	var beam: SpotLight3D = game.view.primary.get_child(0)
	await _without("no volumetric fog", world, "volumetric_fog_enabled", false)
	await _without("no glow", world, "glow_enabled", false)
	await _without("no beam shadow", beam, "shadow_enabled", false)
	await _without("no bounce light", game.view.bounce, "omni_range", 0.01)
	await _without("no antialiasing", get_viewport(), "msaa_3d", Viewport.MSAA_DISABLED)
	await _without("half resolution", get_viewport(), "scaling_3d_scale", get_viewport().scaling_3d_scale * 0.5)
	_go("gallery")
	for i in 60:
		game.silt.stir(PLACES.gallery[0] + Vector3(randf_range(-3, 3), randf_range(-2, 1), randf_range(-8, 1)), 2.0)
	await _measure("in thick silt", 3.0)
	get_tree().quit()


func _go(place: String) -> void:
	var at: Vector3 = PLACES[place][0]
	game.diver.look_toward(PLACES[place][1] - at)
	game.diver.place(Transform3D(game.diver.look_basis(), at))


func _without(label: String, target: Object, property: String, value: Variant) -> void:
	var before: Variant = target.get(property)
	target.set(property, value)
	_go("gallery")
	await _measure(label, 2.0)
	target.set(property, before)


func _measure(label: String, seconds: float) -> void:
	# Let shaders compile and lights settle first.
	await get_tree().create_timer(1.0).timeout
	var viewport := get_viewport().get_viewport_rid()
	var frames := 0
	var worst := 0.0
	var totals := [0.0, 0.0, 0.0, 0.0]
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
		totals[0] += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		totals[1] += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		totals[2] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		totals[3] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("%-22s %6.1f %8.1f %8.2f %8.2f %9.2f %9.2f" % [label, frames / ((last - start) / 1e6), worst,
		totals[0] / frames, totals[1] / frames, totals[2] / frames, totals[3] / frames])
