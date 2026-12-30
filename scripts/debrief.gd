class_name Debrief
extends Control
## The report after a dive: how it ended, the route on the map, what went right and wrong,
## and a timeline. The same screen follows a safe return and a blackout.

signal again
signal leave

const GOOD := Color(0.5, 0.85, 0.6)
const BAD := Color(1.0, 0.68, 0.35)
const PLAIN := Color(0.82, 0.86, 0.86)
const MAX_EVENTS := 40

var _headline: String
var _why: String
var _review: DiveReview


func _init(headline: String, why: String, review: DiveReview) -> void:
	_headline = headline
	_why = why
	_review = review


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.03, 0.94)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 32)
	page.add_theme_constant_override("separation", 8)
	add_child(page)
	_line(page, _headline, 30, Color(0.95, 0.95, 0.92))
	if _why:
		_line(page, _why, 17, PLAIN)
	_line(page, _review.summary(), 14, Color(PLAIN, 0.7))

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	page.add_child(columns)
	var map := _review.map
	map.reparent(columns, false)
	map.visible = true
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_stretch_ratio = 1.1

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var found := _review.findings()
	_section(list, "What to fix", found.wrong, BAD)
	_section(list, "What you did right", found.right, GOOD)
	var events: Array = _review.timeline().slice(-MAX_EVENTS).map(func(event: Array) -> String:
		return "%s   %s%s" % [DiveReview.clock(event[0]), "%d ft   " % event[1] if event[1] >= 0 else "", event[2]])
	_section(list, "During the dive", events, PLAIN)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	page.add_child(buttons)
	_button(buttons, "Dive again", again)
	_button(buttons, "Main menu", leave)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.0)


func _section(list: Control, title: String, lines: Array, color: Color) -> void:
	if lines.is_empty():
		return
	_line(list, title, 17, color)
	for text: String in lines:
		_line(list, text, 15, PLAIN)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	list.add_child(gap)


func _button(row: Control, text: String, pressed: Signal) -> void:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(func() -> void: pressed.emit())
	row.add_child(button)


func _line(page: Control, text: String, points: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	page.add_child(label)
