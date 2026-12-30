extends Node3D
## One rebreather diver in the first 800 ft of the Devil's system.

var diver := Diver.new()
var view := DiverView.new(diver)
var silt := Silt.new(diver)
var hud := Hud.new(diver)
var sound := DiveAudio.new(diver)


func _ready() -> void:
	print("Graphics card: ", RenderingServer.get_video_adapter_name())
	Controls.register()
	var cave := Cave.new()
	add_child(cave)
	diver.flow = cave.flow
	diver.look_toward(CaveLayout.START_LOOK)

	diver.position = CaveLayout.START
	add_child(diver)
	diver.place(Transform3D(diver.look_basis(), CaveLayout.START))
	add_child(view)
	add_child(CaveWater.new(view))
	add_child(silt)
	add_child(Motes.new(view, silt))
	add_child(hud)
	add_child(sound)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_window().size_changed.connect(_limit_resolution)
	_limit_resolution()


## Draws the 3D view at 1080 lines at most and scales it up, to keep laptops cool on 4K screens.
func _limit_resolution() -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = clampf(1080.0 / get_window().size.y, 0.5, 1.0)


func _process(_delta: float) -> void:
	diver.kick = Input.get_axis("kick_back", "kick_forward")
	diver.scull = Input.get_axis("scull_left", "scull_right")
	diver.fast = Input.is_action_pressed("fast_kick")
	diver.pull = Input.is_action_pressed("pull")
	diver.inflate = Input.is_action_pressed("inflate")
	diver.vent = Input.is_action_pressed("vent")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("light"):
		view.light.visible = not view.light.visible
		sound.light_switch()
	elif event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif event.is_action_pressed("help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("readout"):
		hud.readout.visible = not hud.readout.visible
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("fullscreen"):
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
