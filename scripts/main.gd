extends Node3D
## One rebreather diver in the first 800 ft of the Devil's system. Every dive starts at the
## surface with PrepPanel, then the diver is released into the water.

## How long B is held to turn the bailout switch.
const SWITCH_SECONDS := 0.7
const VALVE_SECONDS := 1.6

var cave := Cave.new()
var diver := Diver.new()
var view := DiverView.new(diver)
var silt := Silt.new(diver)
var line_work := LineWork.new(cave.lines, diver)
var water := CaveWater.new(view)
var hud := Hud.new(diver, line_work)
var sound := DiveAudio.new(diver)
var menus := Menus.new(diver)
var prep: PreDive
var dive_log: DiveLog
var gear: GearWear
var goal := DiveGoal.new(diver)
var review: DiveReview

## The diver has climbed out.
var ended := false

var _panel: PrepPanel
## The switch or valve now being turned, and whether this press has turned it.
var _turning := ""
var _turned := false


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
	gear = GearWear.new(diver, silt, view.primary)
	dive_log.gear = gear
	add_child(goal)
	review = DiveReview.new(self)
	hud.task = _task
	_start_prep()
	add_child(menus)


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
	add_child(gear)
	add_child(dive_log)
	add_child(review)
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
	await get_tree().create_timer(4.0, false).timeout
	var story := dive_log.explain(cause)
	_report(story[0], story[1])


## What the R key would do for the dive as a whole.
func _task() -> String:
	if review.can_end():
		return "R   End the dive"
	return goal.prompt()


## The diver is up and climbs out. Missed decompression shows itself here.
func _end_dive() -> void:
	dive_log.note("Back at the surface")
	_hold_still(true)
	ended = true
	for watcher: Node in [gear, dive_log, review]:
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	var bent: Array = dive_log.decompression_result()
	if bent:
		_report(bent[0], bent[1] + " " + review.outcome())
	else:
		_report("Dive complete", review.outcome())


func _report(headline: String, why: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var page := hud.show_debrief(headline, why, review)
	page.again.connect(menus.restart)
	page.leave.connect(menus.restart.bind(true))


func _process(delta: float) -> void:
	diver.rebreather.automatic = not Settings.of("manual_po2")
	if _panel or ended or not diver.body.conscious:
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
	_turn_switches(delta)
	goal.working = Input.is_action_pressed("line")
	# Freeing the logger takes both hands.
	hud.instruments.visible = Input.is_action_pressed("handset") and not goal.busy()


## Turning a switch or a cylinder valve takes a moment, and each press turns it once.
func _turn_switches(delta: float) -> void:
	var gas := diver.rebreather
	var valves := {"oxygen_valve": gas.oxygen, "diluent_valve": gas.diluent, "bailout_valve": gas.bailout}
	var pressed := ""
	for action: String in ["bailout"] + valves.keys():
		if Input.is_action_pressed(action):
			pressed = action
			break
	if pressed != _turning:
		_turning = pressed
		_turned = false
		hud.switching = 0.0
	if pressed == "" or _turned:
		return
	if pressed == "bailout":
		hud.switching_text = "Switching to %s" % ("the loop" if gas.on_bailout else "bailout")
	else:
		hud.switching_text = "%s the %s valve" % ["Shutting" if valves[pressed].open else "Opening", valves[pressed].name.to_lower()]
	# Reaching a valve behind the back takes longer than the switch at the mouth.
	hud.switching += delta / (SWITCH_SECONDS if pressed == "bailout" else VALVE_SECONDS)
	if hud.switching >= 1.0:
		hud.switching = 0.0
		_turned = true
		if pressed == "bailout":
			gas.set_bailout(not gas.on_bailout)
		else:
			gas.turn_valve(valves[pressed], not valves[pressed].open)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif event.is_action_pressed("restart"):
		menus.restart()
	elif _panel or ended or not diver.body.conscious:
		return
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("light"):
		view.primary.on = not view.primary.on
		sound.light_switch()
	elif event.is_action_pressed("third_person"):
		view.third_person = not view.third_person
	elif event.is_action_pressed("backup_light"):
		view.next_backup()
		sound.light_switch()
	elif event.is_action_pressed("line"):
		if review.can_end():
			_end_dive()
		elif not goal.in_reach():
			line_work.use()
	elif event.is_action_pressed("help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("readout"):
		hud.readout.visible = not hud.readout.visible
