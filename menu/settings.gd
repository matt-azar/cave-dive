class_name Settings
## The player's settings. To add one, add a row to ITEMS: the menu shows it by itself.
## Read it anywhere with Settings.of("name"). It can change while the game is paused.

const FILE := "user://settings.cfg"
## A default of true or false makes a switch. A number with a range makes a slider.
const ITEMS := {
	"volume": {"label": "Volume", "default": 1.0, "range": [0.0, 1.0]},
	"look_speed": {"label": "Mouse speed", "default": 1.0, "range": [0.25, 3.0]},
	"invert_look": {"label": "Invert mouse up and down", "default": false},
	"fullscreen": {"label": "Full screen (F11)", "default": false},
	"run_cooler": {"label": "Run cooler", "default": false,
		"note": "On: 30 frames a second, for a cooler, quieter laptop. Off: 60."},
	"manual_po2": {"label": "Manual oxygen control", "default": false,
		"note": "On: you add oxygen by hand to hold PO2. Off: the rebreather holds it."},
}

static var _values := {}


static func of(item: String) -> Variant:
	return _values.get(item, ITEMS[item].default)


static func change(item: String, value: Variant) -> void:
	_values[item] = value
	_apply(item)
	var file := ConfigFile.new()
	for key: String in _values:
		file.set_value("settings", key, _values[key])
	file.save(FILE)


## Only the real game calls this, so tests and tools always run with the defaults.
static func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	for item: String in ITEMS:
		var value: Variant = file.get_value("settings", item, null)
		if typeof(value) == typeof(ITEMS[item].default):
			_values[item] = value
			_apply(item)


static func _apply(item: String) -> void:
	match item:
		"volume":
			AudioServer.set_bus_volume_linear(0, of(item))
		"fullscreen":
			var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if of(item) else DisplayServer.WINDOW_MODE_WINDOWED
			if DisplayServer.window_get_mode() != mode:
				DisplayServer.window_set_mode(mode)
