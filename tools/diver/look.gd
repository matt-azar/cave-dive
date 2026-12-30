extends Node3D
## Saves pictures of the diver in open water, for checking the model and its kicks:
##   godot --path . --fixed-fps 60 res://tools/diver/look.tscn -- --out=DIR [--only=NAME]
## With --game after --out it plays the real cave instead, and says what the model costs to draw.

const SHOTS := {
	"trim_side": {"eye": Vector3(3.2, 0.3, 0.25), "at": Vector3(0, 0.0, 0.3), "times": [0.5]},
	"trim_front": {"eye": Vector3(0.9, 0.25, -2.0), "at": Vector3(0, 0.0, -0.1), "times": [0.5]},
	"trim_back": {"eye": Vector3(-1.5, 1.3, 1.9), "at": Vector3(0, 0.05, 0.1), "times": [0.5]},
	"frog_side": {"kick": 1.0, "eye": Vector3(3.2, 0.3, 0.7), "at": Vector3(0, 0.0, 0.5), "times": [2.45, 2.65, 2.85, 3.05, 3.6, 4.2]},
	"frog_behind": {"kick": 1.0, "eye": Vector3(0.5, 1.1, 3.2), "at": Vector3(0, 0.1, 0.4), "times": [2.45, 2.65, 2.85, 3.05, 3.6, 4.2]},
	"flutter_side": {"kick": 1.0, "fast": true, "eye": Vector3(3.2, 0.3, 0.7), "at": Vector3(0, 0.0, 0.5), "times": [2.0, 2.3, 2.6, 2.9]},
	"back_behind": {"kick": -1.0, "eye": Vector3(0.5, 1.1, 3.2), "at": Vector3(0, 0.1, 0.4), "times": [2.0, 2.4, 2.8, 3.1]},
	"first": {"first": true, "times": [0.6]},
	"first_down": {"first": true, "pitch": -0.5, "times": [0.6]},
	"first_handset": {"first": true, "check": true, "times": [1.2]},
}

var _out := "."
var _only := ""


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		elif argument == "--game":
			await _play()
			return
		elif argument.begins_with("--only="):
			_only = argument.trim_prefix("--only=")
	_add_world()
	for shot: String in SHOTS:
		if _only == "" or shot.begins_with(_only):
			await _take(shot, SHOTS[shot])
	get_tree().quit()


func _add_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.02, 0.05, 0.06)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.75, 0.8)
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	for lamp in [[Vector3(-50, 40, 0), 1.5, Color(1, 0.96, 0.88)], [Vector3(-10, -130, 0), 0.7, Color(0.6, 0.8, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_energy = lamp[1]
		sun.light_color = lamp[2]
		sun.shadow_enabled = lamp[1] > 1.0
		sun.directional_shadow_max_distance = 12.0
		add_child(sun)


func _take(title: String, shot: Dictionary) -> void:
	var diver := Diver.new()
	diver.position = Vector3(0, -20, 0)
	add_child(diver)
	diver.look_pitch = shot.get("pitch", 0.0)
	diver.kick = shot.get("kick", 0.0)
	diver.fast = shot.get("fast", false)
	var view := DiverView.new(diver)
	add_child(view)
	view.model.check_handset = shot.get("check", false)
	var camera := Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	if shot.get("first", false):
		view.camera.make_current()
	else:
		camera.make_current()
	var frame := 0
	for time: float in shot["times"]:
		while frame < int(time * 60.0):
			await get_tree().process_frame
			frame += 1
		if not shot.get("first", false):
			var at := diver.get_global_transform_interpolated().origin
			camera.look_at_from_position(at + shot["eye"], at + shot["at"])
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [_out, title, roundi(time * 100.0)])
	view.queue_free()
	camera.queue_free()
	diver.queue_free()
	await get_tree().process_frame


func _play() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._enter_water()
	game.hud.help.visible = false
	var view: DiverView = game.view
	var diver: Diver = game.diver
	diver.rebreather.powered = true
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var places := {
		"surface": [CaveLayout.START, CaveLayout.START + CaveLayout.START_LOOK],
		"gallery": [Vector3(2, -20, -27), Vector3(3, -22, -40)],
		"lips": [Vector3(4.6, -24.2, -58), Vector3(5.3, -25, -65)],
	}
	for place: String in places:
		var at: Vector3 = places[place][0]
		diver.look_toward(places[place][1] - at)
		diver.place(Transform3D(diver.look_basis(), at))
		Input.action_press("kick_forward")
		for third: bool in [false, true]:
			view.third_person = third
			for time in 3:
				for i in 50:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/game_%s_%s_%d.png" % [_out, place, "third" if third else "first", time])
			var with := await _cost()
			view.model.visible = false
			var without := await _cost()
			view.model.visible = true
			print("%s, %s person: %.2f ms on the card with the diver, %.2f without" % [place, "third" if third else "first", with, without])
	get_tree().quit()


func _cost() -> float:
	var total := 0.0
	for i in 60:
		await get_tree().process_frame
		if i >= 20:
			total += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	return total / 40.0
