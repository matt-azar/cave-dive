extends Node3D
## Step 1 prototype: one diver, one light, one test cave.

var diver := Diver.new()
var view := DiverView.new(diver)
var hud := Hud.new(diver)


func _ready() -> void:
	print("Graphics card: ", RenderingServer.get_video_adapter_name())
	Controls.register()
	add_child(Cave.new())
	_add_water()
	diver.position = CaveLayout.START
	add_child(diver)
	add_child(view)
	add_child(Motes.new(view))
	add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _add_water() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.2, 0.4, 0.45)
	environment.ambient_light_energy = 0.006
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.004, 0.012, 0.014)
	environment.fog_density = 0.055
	# Makes the beam itself visible. Only the Forward+ renderer supports it.
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.018
	environment.volumetric_fog_albedo = Color(0.6, 0.85, 0.9)
	environment.volumetric_fog_length = 24.0
	environment.volumetric_fog_ambient_inject = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	# Daylight falling into the entrance, so there is a way home to look back at.
	var daylight := OmniLight3D.new()
	daylight.position = Vector3(0, -4.2, 2)
	daylight.light_color = Color(0.25, 0.75, 0.85)
	daylight.light_energy = 1.5
	daylight.omni_range = 16.0
	add_child(daylight)


func _process(_delta: float) -> void:
	diver.kick = Input.get_axis("kick_back", "kick_forward")
	diver.scull = Input.get_axis("scull_left", "scull_right")
	diver.fast = Input.is_action_pressed("fast_kick")
	diver.inflate = Input.is_action_pressed("inflate")
	diver.vent = Input.is_action_pressed("vent")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("light"):
		view.light.visible = not view.light.visible
	elif event.is_action_pressed("help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("readout"):
		hud.readout.visible = not hud.readout.visible
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("fullscreen"):
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
