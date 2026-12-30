class_name Hud
extends CanvasLayer
## Plain text readouts for tuning. A wrist handset replaces this in step 2.

const HELP := """Mouse  look
W  frog kick (push, then glide)
Shift + W  flutter kick (faster)
Left mouse  pull along the rock, for flow and squeezes (add S to back out)
S  back kick      A / D  scull sideways
Space  add gas to wing      C  vent gas
F  light      M  mute      Backspace  restart      F11  full screen
Tab  readout      H  hide this help      Esc  free the mouse"""

var diver: Diver
var help := Label.new()
var readout := Label.new()


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	for label: Label in [help, readout]:
		label.add_theme_color_override("font_color", Color(0.7, 0.85, 0.8, 0.85))
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		add_child(label)
	help.text = HELP
	help.position = Vector2(24, 20)
	readout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	readout.position += Vector2(24, -80)


func _process(_delta: float) -> void:
	var climb := diver.linear_velocity.y
	var trend := "level"
	if absf(climb) > 0.03:
		trend = "rising" if climb > 0.0 else "sinking"
	readout.text = "Depth %.1f m  (%s)\nWing %.1f L  (neutral %.0f L)\nSpeed %.2f m/s   Flow %.2f m/s%s" % [
		diver.depth(), trend, diver.buoyancy.volume(diver.depth()),
		diver.buoyancy.neutral_volume, diver.linear_velocity.length(),
		diver.current.length(), "   Rock in reach" if diver.rock_in_reach else ""]
