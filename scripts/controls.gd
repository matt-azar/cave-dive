class_name Controls
## Registers the input actions. Uses key positions, so WASD works on any layout.

const KEYS := {
	"kick_forward": [KEY_W, KEY_UP],
	"kick_back": [KEY_S, KEY_DOWN],
	"scull_left": [KEY_A, KEY_LEFT],
	"scull_right": [KEY_D, KEY_RIGHT],
	"fast_kick": [KEY_SHIFT],
	"inflate": [KEY_SPACE],
	"vent": [KEY_C, KEY_CTRL],
	"add_diluent": [KEY_Q],
	"add_oxygen": [KEY_E],
	"bailout": [KEY_B],
	"oxygen_valve": [KEY_1],
	"diluent_valve": [KEY_2],
	"bailout_valve": [KEY_3],
	"light": [KEY_F],
	"backup_light": [KEY_G],
	"line": [KEY_R],
	"third_person": [KEY_V],
	"mute": [KEY_M],
	"restart": [KEY_BACKSPACE],
	"handset": [KEY_TAB],
	"readout": [KEY_F3],
	"help": [KEY_H],
	"pause": [KEY_ESCAPE],
	"fullscreen": [KEY_F11],
}


static func register() -> void:
	for button: Array in [["pull", MOUSE_BUTTON_LEFT], ["hold_line", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(button[0]):
			var click := InputEventMouseButton.new()
			click.button_index = button[1]
			InputMap.add_action(button[0])
			InputMap.action_add_event(button[0], click)
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
