class_name Menus
extends CanvasLayer
## Start menu and pause menu. While one is open the dive stands still and the 3D view is off,
## so the graphics card rests.

const TEXT := Color(0.8, 0.86, 0.85)
const FAINT := Color(0.8, 0.86, 0.85, 0.6)
const GOLD := Color(0.95, 0.72, 0.2)
const COLUMN := 250.0
const MARGIN := 48.0

## Turn off for a mode without pausing: Esc still opens the menu, but the dive goes on
## and there is no map.
static var can_pause := true
## Set before a reload to go straight into the dive.
static var _skip_start := false

var diver: Diver
var is_open := false

var _started := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _hidden: Array[CanvasLayer] = []
var _backdrop := TextureRect.new()
var _shade := ColorRect.new()
var _title := Label.new()
var _subtitle := Label.new()
var _buttons := VBoxContainer.new()
var _page := MarginContainer.new()


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	layer = 100
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	# Tests and tools add the game below their own node and want no menu.
	if get_parent().get_parent() != get_tree().root:
		_started = true
		return
	Settings.load_saved()
	if _skip_start:
		_skip_start = false
		_started = true
	else:
		_backdrop.texture = preload("res://menu/backdrop.jpg")
		_open()


func _exit_tree() -> void:
	if is_open:
		_rest(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Settings.change("fullscreen", get_window().mode != Window.MODE_FULLSCREEN)
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not is_open:
			_backdrop.texture = _blurred_view()
			_open()
		elif _page.get_meta("page", "") in ["settings", "controls"]:
			_show_home()
		elif _started:
			close()


func close() -> void:
	is_open = false
	visible = false
	_started = true
	for other in _hidden:
		other.visible = true
	_hidden.clear()
	_rest(false)
	Input.mouse_mode = _mouse_before


## Starts the dive over, or goes back to the start menu.
func restart(to_start_menu := false) -> void:
	_skip_start = not to_start_menu
	get_tree().paused = false
	get_tree().reload_current_scene()


func _open() -> void:
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for other in get_parent().get_children():
		if other is CanvasLayer and other != self and other.visible:
			other.visible = false
			_hidden.append(other)
	visible = true
	_rest(true)
	_title.text = "Paused" if _started else "Cave Dive"
	_shade.color = Color(0.0, 0.02, 0.03, 0.75 if _started else 0.55)
	_subtitle.text = CaveLayout.TITLE
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	if _started:
		_button("Resume", close)
		_button("Restart dive", restart)
	else:
		_button("Dive", close)
	_button("Settings", _show_settings)
	_button("Controls", _show_controls)
	if _started:
		_button("Main menu", restart.bind(true))
	_button("Quit", get_tree().quit)
	_show_home()


func _rest(on: bool) -> void:
	get_tree().paused = on and (can_pause or not _started)
	var idle := get_tree().paused
	var viewport := get_viewport()
	viewport.disable_3d = idle
	viewport.msaa_2d = Viewport.MSAA_4X if idle else Viewport.MSAA_DISABLED
	# Redraw only when something in the menu changes.
	OS.low_processor_usage_mode = idle
	OS.low_processor_usage_mode_sleep_usec = 16000


## The last frame, shrunk so far that stretching it back blurs it.
func _blurred_view() -> Texture2D:
	if not can_pause:
		return null
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return null
	image.convert(Image.FORMAT_RGB8)
	while image.get_width() > 100:
		image.shrink_x2()
	image.resize(image.get_width() * 8, image.get_height() * 8, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(image)


func _build() -> void:
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)

	var root := HBoxContainer.new()
	root.theme = _theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	root.add_theme_constant_override("separation", 40)
	add_child(root)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN
	root.add_child(column)
	_title.add_theme_font_size_override("font_size", 40)
	column.add_child(_title)
	_subtitle.add_theme_color_override("font_color", FAINT)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_subtitle)
	var gap := Control.new()
	gap.custom_minimum_size.y = 28
	column.add_child(gap)
	_buttons.add_theme_constant_override("separation", 6)
	column.add_child(_buttons)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_page)


func _button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	_buttons.add_child(button)


func _set_page(page: String, content: Control) -> void:
	for old in _page.get_children():
		_page.remove_child(old)
		old.queue_free()
	_page.set_meta("page", page)
	if content:
		_page.add_child(content)


## The pause menu shows the map. The start menu shows only the picture.
func _show_home() -> void:
	_set_page("home", CaveMap.new(diver) if _started and can_pause else null)
	(_buttons.get_child(0) as Button).grab_focus()


func _show_controls() -> void:
	var text := Label.new()
	text.text = Hud.HELP
	text.add_theme_constant_override("line_spacing", 10)
	_set_page("controls", _panel("Controls", text))


func _show_settings() -> void:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	for item: String in Settings.ITEMS:
		var about: Dictionary = Settings.ITEMS[item]
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = about.label
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if about.has("range"):
			var slider := HSlider.new()
			slider.min_value = about.range[0]
			slider.max_value = about.range[1]
			slider.step = 0.05
			slider.value = Settings.of(item)
			slider.custom_minimum_size.x = 260
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.value_changed.connect(func(value: float) -> void: Settings.change(item, value))
			row.add_child(slider)
		else:
			var switch := CheckButton.new()
			switch.button_pressed = Settings.of(item)
			switch.text = "On" if switch.button_pressed else "Off"
			switch.toggled.connect(func(value: bool) -> void:
				switch.text = "On" if value else "Off"
				Settings.change(item, value))
			row.add_child(switch)
		rows.add_child(row)
		if about.has("note"):
			var note := Label.new()
			note.text = about.note
			note.add_theme_color_override("font_color", FAINT)
			note.add_theme_font_size_override("font_size", 14)
			rows.add_child(note)
	_set_page("settings", _panel("Settings", rows))


func _panel(heading: String, content: Control) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size.x = 640
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	var title := Label.new()
	title.text = heading
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	column.add_child(content)
	panel.add_child(column)
	return panel


func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", _box(Color(0.02, 0.05, 0.06, 0.85), 24.0))
	theme.set_font_size("font_size", "Button", 20)
	theme.set_color("font_color", "Button", TEXT)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", GOLD)
	for state in ["normal", "hover", "pressed"]:
		theme.set_stylebox(state, "Button", _box(Color(0.02, 0.05, 0.06, 0.6 if state == "normal" else 0.95), 10.0))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "CheckButton", _box(Color.TRANSPARENT, 4.0))
	theme.set_font_size("font_size", "CheckButton", 17)
	theme.set_color("button_unchecked_color", "CheckButton", Color(1.6, 1.6, 1.6))
	var focus := _box(Color.TRANSPARENT, 10.0)
	focus.border_width_left = 3
	focus.border_color = GOLD
	theme.set_stylebox("focus", "Button", focus)
	return theme


func _box(color: Color, padding: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(3)
	box.set_content_margin_all(padding)
	return box
