class_name PrepPanel
extends Control
## The surface screen: the checklist card, one station at a time, and the unit's instruments.
## The card is only paper. The diver can check off a step without doing it.

signal entered_water

const NOTES := {
	"": "Something may be wrong with the gear today. Work down the card from the top. The instruments and the parts themselves will show it.",
	"scrubber": "Look at the absorbent and the O-ring before you close the lid.\nThe log on the canister reads: %s.",
	"gases": "The tape on a cylinder is not a check. Put the analyzer on each one and read its pressure.\nBailout should be near 3000 psi. Oxygen and diluent should be above 1000.",
	"negative": "Suck the loop down, close the mouthpiece before you let go of the breath, then watch the needle for %d seconds.",
	"positive": "Blow the loop full, close the mouthpiece right away, then watch the needle for %d seconds.",
	"electronics": "Turn the unit on. A good battery reads 3.7 V or more. The three cells should roughly agree in air.\nFire the solenoid and listen: it should snap at once.",
	"calibrate": "Fill the loop with oxygen, let the numbers settle, compare the cells, then calibrate.",
	"valves": "Each valve is shut until you open it. The handle lies in line with the cylinder when open.",
	"wing": "With the unit on your back, press each button. Every one should move gas and its gauge should hold.",
	"lights": "Turn each light on and compare them. A weak light at the surface won't last the dive.",
	"bailout": "Take two breaths from the bailout regulator while you watch its gauge.",
	"prebreathe": "Hold the button to breathe on the loop, ten times faster than real time. PO2 should settle near %.1f.\nThis proves oxygen control. It often misses a bad scrubber.",
}
const PAPER := Color(0.91, 0.9, 0.85)
const INK := Color(0.12, 0.13, 0.15)

var prep: PreDive
var diver: Diver
var sound: DiveAudio
var _station := ""
var _rows := {}
var _sketch: PrepSketch
var _note := Label.new()
var _plan := Label.new()
var _map: CaveMap
var _instruments: Instruments
var _buttons := HFlowContainer.new()
var _result := Label.new()
var _dial := Gauge.new("LOOP", 170.0)
var _held := {}


func _init(checks: PreDive, target: Diver, audio: DiveAudio) -> void:
	prep = checks
	diver = target
	sound = audio


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	margin.add_child(columns)
	columns.add_child(_make_card())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(_make_station())
	_instruments = Instruments.new(diver)
	right.add_child(_instruments)
	right.add_child(_make_footer())
	open_station("")


func _make_theme() -> Theme:
	var look := Theme.new()
	look.default_font_size = 16
	for state in [["normal", Color(0.13, 0.22, 0.26)], ["hover", Color(0.19, 0.32, 0.37)], ["pressed", Color(0.1, 0.42, 0.45)], ["disabled", Color(0.12, 0.13, 0.14)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = state[1]
		box.set_corner_radius_all(5)
		box.set_content_margin_all(9)
		box.content_margin_left = 14
		box.content_margin_right = 14
		look.set_stylebox(state[0], "Button", box)
	look.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		look.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	return look


func _panel(color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(8)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 10
	panel.add_theme_stylebox_override("panel", box)
	return panel


func _make_card() -> Control:
	var card := _panel(PAPER)
	card.custom_minimum_size.x = 400
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	card.add_child(rows)
	var heading := Label.new()
	heading.text = "PRE-DIVE CHECKLIST"
	heading.add_theme_color_override("font_color", INK)
	heading.add_theme_font_size_override("font_size", 21)
	rows.add_child(heading)
	var plan := Button.new()
	plan.text = "Dive plan: %s" % DivePlan.TITLE
	plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plan.alignment = HORIZONTAL_ALIGNMENT_LEFT
	plan.focus_mode = Control.FOCUS_NONE
	plan.pressed.connect(open_station.bind(""))
	rows.add_child(plan)
	for i in PreDive.STEPS.size():
		var id: String = PreDive.STEPS[i][0]
		var row := HBoxContainer.new()
		var tick := CheckBox.new()
		tick.focus_mode = Control.FOCUS_NONE
		tick.add_theme_color_override("checkbox_checked_color", Color(0.05, 0.4, 0.3))
		tick.add_theme_color_override("checkbox_unchecked_color", INK)
		tick.toggled.connect(func(on: bool) -> void:
			if on:
				prep.ticked[id] = true
			else:
				prep.ticked.erase(id))
		var button := Button.new()
		button.text = "%d.  %s" % [i + 1, PreDive.STEPS[i][1]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		for state in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, INK)
		button.pressed.connect(open_station.bind(id))
		row.add_child(tick)
		row.add_child(button)
		rows.add_child(row)
		_rows[id] = [tick, button]
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(spacer)
	var advice := Label.new()
	advice.text = "Click a step to do it. Check it off yourself.\nNothing stops you from skipping one."
	advice.add_theme_color_override("font_color", INK.lightened(0.25))
	advice.add_theme_font_size_override("font_size", 14)
	rows.add_child(advice)
	return card


func _make_station() -> Control:
	var panel := _panel(Color(0.03, 0.055, 0.065, 0.93))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	panel.add_child(columns)
	_sketch = PrepSketch.new(prep)
	columns.add_child(_sketch)
	_plan.text = DivePlan.text()
	_plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plan.add_theme_font_size_override("font_size", 15)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 12)
	columns.add_child(side)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map = CaveMap.new(diver)
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.plan_only = true
	side.add_child(_plan)
	side.add_child(_note)
	side.add_child(_map)
	_buttons.add_theme_constant_override("h_separation", 8)
	_buttons.add_theme_constant_override("v_separation", 8)
	side.add_child(_buttons)
	_dial.unit = "mbar"
	_dial.low = -40.0
	_dial.high = 40.0
	_dial.major = 20.0
	_dial.red_below = -40.0
	_dial.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(_dial)
	_result.add_theme_color_override("font_color", Color(0.98, 0.85, 0.45))
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_result)
	return panel


func _make_footer() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var ready_unit := Button.new()
	ready_unit.text = "Skip: use a fully checked unit"
	ready_unit.focus_mode = Control.FOCUS_NONE
	ready_unit.pressed.connect(func() -> void:
		prep.complete_all()
		entered_water.emit())
	row.add_child(ready_unit)
	var enter := Button.new()
	enter.text = "Enter the water"
	enter.focus_mode = Control.FOCUS_NONE
	var bright := StyleBoxFlat.new()
	bright.bg_color = Color(0.1, 0.48, 0.5)
	bright.set_corner_radius_all(5)
	bright.set_content_margin_all(9)
	bright.content_margin_left = 24
	bright.content_margin_right = 24
	enter.add_theme_stylebox_override("normal", bright)
	enter.pressed.connect(func() -> void: entered_water.emit())
	row.add_child(enter)
	return row


func open_station(id: String) -> void:
	_station = id
	_sketch.station = id
	_sketch.visible = id != ""
	_plan.visible = id == ""
	_map.visible = id == ""
	_instruments.visible = id != ""
	_result.text = ""
	_held.clear()
	prep.prebreathing = false
	for child in _buttons.get_children():
		child.queue_free()
	for row: String in _rows:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.72, 0.78, 0.74) if row == id else Color(0, 0, 0, 0)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(5)
		_rows[row][1].add_theme_stylebox_override("normal", box)
		var hover := box.duplicate()
		hover.bg_color = Color(0.8, 0.83, 0.79)
		_rows[row][1].add_theme_stylebox_override("hover", hover)
		_rows[row][1].add_theme_stylebox_override("pressed", hover)
	var note: String = NOTES[id]
	_dial.visible = id in ["negative", "positive"]
	match id:
		"scrubber":
			note = note % ("packed today, 0 minutes used" if prep.absorbent_fresh else "packed last week, 156 minutes used")
			prep.inspect_scrubber()
			_add("Repack with fresh absorbent", func() -> void:
				prep.repack()
				open_station(id)
				_result.text = "Fresh absorbent packed and tapped down. Scrubber timer reset.")
			_add("Fit an O-ring and close the lid", func() -> void:
				prep.seat_ring()
				_result.text = "The ring is in its groove and the lid is closed.")
		"gases":
			for cylinder in prep.cylinders():
				_add("Analyze %s" % cylinder.name.to_lower(), func() -> void:
					prep.analyze(cylinder)
					_result.text = "%s: analyzer reads %.1f%% oxygen. Pressure %d psi." % [cylinder.name, cylinder.oxygen * 100.0 - 0.3, roundi(cylinder.psi() / 10.0) * 10])
			for cylinder in prep.cylinders():
				_add("Swap %s" % cylinder.name.to_lower(), func() -> void:
					prep.swap(cylinder)
					_result.text = "Fitted another %s cylinder. It has not been analyzed." % cylinder.name.to_lower())
		"negative", "positive":
			note = note % int(PreDive.TEST_SECONDS)
			var down := id == "negative"
			_add_hold("Suck the loop down" if down else "Fill the loop", func(delta: float) -> void: prep.pump(-1.0 if down else 1.0, delta))
			_add("Open or close the mouthpiece", func() -> void:
				prep.set_mouthpiece(not prep.mouthpiece_closed)
				_result.text = ""
				sound.valve_turn())
			_add("Reseat the hoses" if down else "Replace the counterlung seal", func() -> void:
				if down:
					prep.reseat_hoses()
				else:
					prep.replace_seal()
				_result.text = "Done. Run the test again from the start.")
		"electronics":
			_add("Turn the unit on or off", func() -> void:
				prep.set_power(not prep.gas.powered)
				sound.light_switch()
				_result.text = "Battery %.1f V. Head-up light works." % prep.gas.battery_volts() if prep.gas.powered else "Unit off.")
			_add("Fire the solenoid", func() -> void:
				if not prep.gas.powered:
					_result.text = "Nothing happens. The unit is off."
				elif prep.gas.solenoid_worn:
					_result.text = "A pause, then a dull click."
				else:
					sound.solenoid()
					_result.text = "A sharp snap, right away.")
			_add("Replace the battery", func() -> void:
				prep.replace_battery()
				_result.text = "Battery %.1f V." % prep.gas.battery_volts())
			_add("Replace the solenoid", func() -> void:
				prep.replace_solenoid()
				_result.text = "New solenoid fitted.")
		"calibrate":
			_add("Fill the loop with oxygen", func() -> void:
				prep.flush_oxygen()
				_result.text = "Loop flushed three times with oxygen.")
			_add("Calibrate", func() -> void:
				if prep.gas.powered:
					prep.calibrate()
					_result.text = "The unit now reads this gas as 0.98."
				else:
					_result.text = "Nothing happens. The unit is off.")
			_add("Replace the cells", func() -> void:
				prep.replace_cells()
				_result.text = "Three new cells fitted. They are not calibrated yet.")
		"valves":
			for cylinder in prep.cylinders():
				_add("Turn the %s valve" % cylinder.name.to_lower(), func() -> void: prep.turn_valve(cylinder))
		"wing":
			_add_hold("Inflate the wing", func(delta: float) -> void:
				_result.text = "The wing fills." if prep.test_wing(delta) else "Nothing comes out. The diluent gauge drops to zero.")
			_add_hold("Press the oxygen button", func(_delta: float) -> void:
				prep.gas.add_oxygen = true
				_result.text = "Oxygen hisses into the loop." if prep.gas.oxygen.delivers() else "No gas. The oxygen gauge drops to zero.")
			_add_hold("Press the diluent button", func(_delta: float) -> void:
				prep.gas.add_diluent = true
				_result.text = "Diluent hisses into the loop." if prep.gas.diluent.delivers() else "No gas. The diluent gauge drops to zero.")
		"lights":
			var names := ["primary", "backup 1", "backup 2"]
			for i in 3:
				_add("Switch %s" % names[i], func() -> void:
					prep.test_light(i)
					sound.light_switch())
			_add("New battery in primary", prep.new_batteries.bind(0))
			_add("New battery in backup 1", prep.new_batteries.bind(1))
		"bailout":
			_add("Take a breath", func() -> void:
				_result.text = "Gas flows and the needle stays steady." if prep.breathe_bailout() else "Half a breath, then nothing. The needle drops to zero.")
		"prebreathe":
			note = note % Rebreather.LOW_SETPOINT
			_add_hold("Hold to breathe", func(_delta: float) -> void: prep.prebreathing = true)
	_note.text = note


func _add(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_buttons.add_child(button)


## A button that keeps acting while it is held down.
func _add_hold(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(func() -> void: _held[text] = action)
	button.button_up.connect(func() -> void: _held.erase(text))
	_buttons.add_child(button)


func _physics_process(delta: float) -> void:
	prep.gas.add_oxygen = false
	prep.gas.add_diluent = false
	prep.prebreathing = false
	for key: String in _held:
		_held[key].call(delta)
	prep.step(delta)
	_dial.value = prep.loop_mbar
	if _station in ["negative", "positive"]:
		if prep.mouthpiece_closed:
			_result.text = "Mouthpiece closed. Holding: %d s" % mini(int(prep.hold_seconds(_station)), 99)
		elif not _result.text.begins_with("Done"):
			_result.text = "Mouthpiece open."
	elif _station == "prebreathe" and prep.prebreathed > 0.0:
		var body := diver.body
		var feel := "Breathing is easy."
		if body.co2 > 0.45:
			feel = "You are panting and your head hurts."
		_result.text = "%d:%02d on the loop. %s" % [int(prep.prebreathed) / 60, int(prep.prebreathed) % 60, feel]
