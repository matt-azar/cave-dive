extends Node3D
## One rebreather diver in the first 800 ft of the Devil's system. Every dive starts at the
## surface with PrepPanel, then the diver is released into the water.

## How long B is held to turn the bailout switch.
const SWITCH_SECONDS := 0.7

var cave := Cave.new()
var diver := Diver.new()
var view := DiverView.new(diver)
var silt := Silt.new(diver)
var line_work := LineWork.new(cave.lines, diver)
var water := CaveWater.new(view)
var hud := Hud.new(diver, line_work)
var sound := DiveAudio.new(diver)
var prep: PreDive
var dive_log: DiveLog

var _panel: PrepPanel
var _bailout_turned := false


func _ready() -> void:
	print("Graphics card: ", RenderingServer.get_video_adapter_name())
	Controls.register()
	add_child(cave)
	diver.flow = cave.flow
	diver.look_toward(CaveLayout.START_LOOK)

	diver.position = CaveLayout.START
	add_child(diver)
	diver.place(Transform3D(diver.look_basis(), CaveLayout.START))
	add_child(view)
	add_child(water)
	add_child(silt)
	add_child(Motes.new(view, silt))
	add_child(hud)
	add_child(line_work)
	add_child(sound)
	add_child(Graphics.new())
	line_work.in_open_water = func(at: Vector3) -> bool: return water.daylight_at(at) > 0.12
	diver.body.blacked_out.connect(_on_blackout)
	prep = PreDive.new(diver, view.lamps())
	dive_log = DiveLog.new(self)
	dive_log.prep = prep
	_start_prep()


func _start_prep() -> void:
	_hold_still(true)
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel = PrepPanel.new(prep, diver, sound)
	_panel.entered_water.connect(_enter_water)
	var layer := CanvasLayer.new()
	layer.add_child(_panel)
	add_child(layer)


func _enter_water() -> void:
	prep.enter_water()
	_panel.get_parent().queue_free()
	_panel = null
	hud.visible = true
	add_child(dive_log)
	_hold_still(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Keeps the diver in place at the surface.
func _hold_still(still: bool) -> void:
	for part: RigidBody3D in [diver, diver.hips, diver.shins]:
		part.freeze = still
	diver.set_physics_process(not still)


func _on_blackout(cause: String) -> void:
	if _panel:
		_panel.get_parent().queue_free()
		_panel = null
		hud.visible = true
	for lamp in view.lamps():
		lamp.on = false
	await get_tree().create_timer(4.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var story := dive_log.explain(cause)
	hud.show_debrief(story[0], story[1], dive_log.surface_mistakes(), dive_log.events)


func _process(delta: float) -> void:
	diver.rebreather.automatic = not Settings.of("manual_po2")
	if _panel or not diver.body.conscious:
		return
	diver.kick = Input.get_axis("kick_back", "kick_forward")
	diver.scull = Input.get_axis("scull_left", "scull_right")
	diver.fast = Input.is_action_pressed("fast_kick")
	diver.pull = Input.is_action_pressed("pull")
	diver.inflate = Input.is_action_pressed("inflate")
	diver.vent = Input.is_action_pressed("vent")
	diver.rebreather.add_diluent = Input.is_action_pressed("add_diluent")
	diver.rebreather.add_oxygen = Input.is_action_pressed("add_oxygen")
	line_work.reaching = Input.is_action_pressed("hold_line")
	hud.instruments.visible = Input.is_action_pressed("handset")
	_turn_bailout_switch(delta)


## Turning the switch takes a moment, and each press turns it once.
func _turn_bailout_switch(delta: float) -> void:
	if not Input.is_action_pressed("bailout"):
		hud.switching = 0.0
		_bailout_turned = false
	elif not _bailout_turned:
		hud.switching += delta / SWITCH_SECONDS
		if hud.switching >= 1.0:
			hud.switching = 0.0
			_bailout_turned = true
			diver.rebreather.set_bailout(not diver.rebreather.on_bailout)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("fullscreen"):
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif _panel or not diver.body.conscious:
		return
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("light"):
		view.primary.on = not view.primary.on
		sound.light_switch()
	elif event.is_action_pressed("backup_light"):
		view.next_backup()
		sound.light_switch()
	elif event.is_action_pressed("line"):
		line_work.use()
	elif event.is_action_pressed("help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("readout"):
		hud.readout.visible = not hud.readout.visible
