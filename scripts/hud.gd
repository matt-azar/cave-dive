class_name Hud
extends CanvasLayer
## What the diver sees besides the cave: the handset while it is raised, the head-up light by
## the mask, short prompts, failing eyesight, and the account of the dive afterward.

const HELP := """Mouse  look
W  frog kick        Shift + W  flutter kick (fast, stirs silt)
S  back kick        A / D  scull sideways
Left mouse  pull along the rock
Right mouse  hold the guideline and follow it
R  tie off, tie in, or reel in line
Space / C  add or vent wing gas
Hold Tab  handset and gauges
Q / E  add diluent / oxygen by hand
Hold B  switch to bailout or back
Hold 1 / 2 / 3  turn the oxygen / diluent / bailout valve
F  primary light        G  backup lights
Backspace  restart        F11  full screen        M  mute
H  hide this help        Esc  pause and map"""

var diver: Diver
var line_work: LineWork
var help := Label.new()
## True state of everything, for tuning.
var readout := Label.new()
var instruments: Instruments
## How far the bailout switch has been held, 0 to 1.
var switching := 0.0
var switching_text := ""

var _prompt := Label.new()
var _light := Panel.new()
var _light_style := StyleBoxFlat.new()
var _vision := ColorRect.new()
var _dark := 0.0


func _init(target: Diver, lines: LineWork) -> void:
	diver = target
	line_work = lines
	instruments = Instruments.new(diver)


func _ready() -> void:
	_vision.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vision.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vision.material = ShaderMaterial.new()
	_vision.material.shader = preload("res://shaders/vision.gdshader")
	add_child(_vision)
	for label: Label in [help, readout, _prompt]:
		label.add_theme_color_override("font_color", Color(0.8, 0.9, 0.86, 0.9))
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	help.text = HELP
	help.position = Vector2(24, 20)
	readout.position = Vector2(860, 20)
	readout.visible = false
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y -= 60
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_light_style.set_corner_radius_all(6)
	_light.add_theme_stylebox_override("panel", _light_style)
	_light.size = Vector2(11, 11)
	_light.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_light.position += Vector2(-330, -26)
	add_child(_light)
	add_child(instruments)
	instruments.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	instruments.grow_horizontal = Control.GROW_DIRECTION_BOTH
	instruments.grow_vertical = Control.GROW_DIRECTION_BEGIN
	instruments.offset_bottom = -34
	instruments.visible = false


func _process(delta: float) -> void:
	var gas := diver.rebreather
	_prompt.visible = not instruments.visible and diver.body.conscious
	if switching > 0.0:
		_prompt.text = switching_text
	elif line_work.feel:
		_prompt.text = line_work.feel
	else:
		var action := line_work.prompt()
		_prompt.text = "R   " + action if action else ""
	_blink(gas)
	if not diver.body.conscious:
		_dark = move_toward(_dark, 1.0, delta / 3.5)
	_vision.material.set_shader_parameter("tunnel", diver.body.tunnel())
	_vision.material.set_shader_parameter("dark", _dark)
	if readout.visible:
		_write_readout(gas)


## The head-up light: slow green is good, yellow is a warning, fast red means look now.
func _blink(gas: Rebreather) -> void:
	var beat: float = [2500.0, 1000.0, 300.0][gas.alarm]
	var lit := fmod(Time.get_ticks_msec(), beat) < beat * 0.5
	_light.visible = gas.powered and lit and _dark < 0.5
	_light_style.bg_color = [Color(0.2, 0.9, 0.35, 0.85), Color(1.0, 0.8, 0.15), Color(1.0, 0.15, 0.1)][gas.alarm]


func _write_readout(gas: Rebreather) -> void:
	var body := diver.body
	readout.text = "%d fps\nDepth %.1f m   climb %.2f m/s\nWing %.1f L   loop %.1f L\nSpeed %.2f   flow %.2f m/s\nTrue PO2 %.2f   inhaled CO2 %.3f\nWater %.1f L   scrubber %d%%\nEffort %.2f   stress %.2f\nCO2 %.2f   oxygen exposure %d%%\nBreaths %.0f/min" % [
		Engine.get_frames_per_second(), diver.depth(), diver.linear_velocity.y,
		diver.buoyancy.volume(diver.depth()), gas.volume(), diver.linear_velocity.length(),
		diver.current.length(), gas.po2(), gas.inspired_co2, gas.water,
		roundi(gas.scrubber_fraction() * 100.0), body.exertion, body.stress, body.co2,
		roundi(body.cns * 100.0), body.breathing_rate()]


func show_debrief(headline: String, why: String, mistakes: Array[String], events: Array) -> void:
	instruments.visible = false
	help.visible = false
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 150
	page.offset_right = -150
	page.offset_top = 60
	page.add_theme_constant_override("separation", 10)
	add_child(page)
	_line(page, headline, 32, Color(0.95, 0.95, 0.92))
	_line(page, why, 19, Color(0.85, 0.88, 0.88))
	if mistakes:
		_line(page, "\nAt the surface", 17, Color(0.95, 0.75, 0.35))
		for text in mistakes.slice(0, 7):
			_line(page, text, 16, Color(0.8, 0.83, 0.83))
	if events:
		_line(page, "\nDuring the dive", 17, Color(0.95, 0.75, 0.35))
		for event in events.slice(-9):
			_line(page, "%d:%02d   %d ft   %s" % [int(event[0]) / 60, int(event[0]) % 60, event[1], event[2]], 16, Color(0.8, 0.83, 0.83))
	_line(page, "\nBackspace to start again", 16, Color(0.6, 0.7, 0.7))
	page.modulate.a = 0.0
	create_tween().tween_property(page, "modulate:a", 1.0, 1.5)


func _line(page: Control, text: String, points: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	page.add_child(label)
