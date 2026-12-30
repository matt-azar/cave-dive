class_name Controls
## Registers the input actions. Uses key positions, so WASD works on any layout.
## Q, E, R, B, G and the right mouse button are kept free for the rebreather, line and backups.

const KEYS := {
	"kick_forward": [KEY_W, KEY_UP],
	"kick_back": [KEY_S, KEY_DOWN],
	"scull_left": [KEY_A, KEY_LEFT],
	"scull_right": [KEY_D, KEY_RIGHT],
	"fast_kick": [KEY_SHIFT],
	"inflate": [KEY_SPACE],
	"vent": [KEY_C, KEY_CTRL],
	"light": [KEY_F],
	"mute": [KEY_M],
	"restart": [KEY_BACKSPACE],
	"readout": [KEY_TAB],
	"help": [KEY_H],
	"release_mouse": [KEY_ESCAPE],
	"fullscreen": [KEY_F11],
}


static func register() -> void:
	if not InputMap.has_action("pull"):
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.add_action("pull")
		InputMap.action_add_event("pull", click)
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
