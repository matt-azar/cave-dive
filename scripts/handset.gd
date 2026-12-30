class_name Handset
extends Control
## The wrist computer's screen. It shows only what the electronics know, so a bad cell or a
## dead battery misleads the diver here first. DiverModel can show the same Control on the
## wrist through a SubViewport.

const SCREEN := Vector2(320, 190)
const GREEN := Color(0.35, 0.95, 0.45)
const YELLOW := Color(1.0, 0.85, 0.2)
const RED := Color(1.0, 0.25, 0.2)
const DIM := Color(0.5, 0.62, 0.7)

var diver: Diver


func _init(target: Diver) -> void:
	diver = target
	custom_minimum_size = SCREEN + Vector2(28, 28)
	size = custom_minimum_size


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _po2_color(value: float) -> Color:
	var gas := diver.rebreather
	if value < 0.4 or value > 1.6:
		return RED if Time.get_ticks_msec() % 700 < 450 else RED.darkened(0.6)
	return YELLOW if absf(value - gas.setpoint()) > 0.25 else GREEN


func _text(at: Vector2, text: String, points: int, color: Color) -> void:
	draw_string(get_theme_default_font(), at + Vector2(14, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _draw() -> void:
	var gas := diver.rebreather
	var case := StyleBoxFlat.new()
	case.bg_color = Color(0.085, 0.09, 0.095)
	case.border_color = Color(0.2, 0.21, 0.22)
	case.set_border_width_all(3)
	case.set_corner_radius_all(16)
	case.shadow_color = Color(0, 0, 0, 0.6)
	case.shadow_size = 12
	draw_style_box(case, Rect2(Vector2.ZERO, SCREEN + Vector2(28, 28)))
	draw_rect(Rect2(Vector2(14, 14), SCREEN), Color(0.008, 0.012, 0.016))
	if not gas.powered:
		return
	_text(Vector2(12, 20), "DEPTH ft", 13, DIM)
	_text(Vector2(12, 60), str(maxi(roundi(diver.depth() * CaveLines.FEET - 1.5), 0)), 42, Color.WHITE)
	_text(Vector2(128, 20), "TIME", 13, DIM)
	_text(Vector2(128, 56), "%d:%02d" % [int(gas.dive_seconds) / 60, int(gas.dive_seconds) % 60], 30, Color.WHITE)
	_text(Vector2(226, 20), "SCRUB min", 13, DIM)
	_text(Vector2(226, 56), str(roundi(gas.scrubber_minutes())), 30, RED if gas.scrubber_minutes() < 17.0 else Color.WHITE)
	draw_line(Vector2(22, 86), Vector2(SCREEN.x + 6, 86), Color(0.2, 0.26, 0.3), 1.0)
	_text(Vector2(12, 92), "PO2", 13, DIM)
	var values := gas.readings()
	for i in 3:
		_text(Vector2(12 + i * 104, 132), "%.2f" % values[i], 38, _po2_color(values[i]))
	_text(Vector2(12, 158), "SET %.1f  %s" % [gas.setpoint(), "AUTO" if gas.automatic else "MANUAL"], 15, DIM)
	_draw_stops()
	_text(Vector2(248, 158), "BAILOUT" if gas.on_bailout else "LOOP", 15, YELLOW if gas.on_bailout else DIM)
	var warning := _warning()
	if warning:
		var strip := Rect2(Vector2(14, 14 + 166), Vector2(SCREEN.x, 24))
		draw_rect(strip, RED if gas.alarm == 2 else Color(0.75, 0.6, 0.05))
		_text(Vector2(12, 183), warning, 15, Color.WHITE if gas.alarm == 2 else Color.BLACK)


## No-stop time left, or the next stop and the minutes to reach the surface.
func _draw_stops() -> void:
	var deco := diver.deco
	if deco.next_stop <= 0.0:
		_text(Vector2(132, 158), "NO STOP %d" % deco.no_stop_minutes, 15, YELLOW if deco.no_stop_minutes < 5 else DIM)
		return
	var broken := diver.depth() < deco.ceiling() - 0.5
	_text(Vector2(132, 158), "STOP %d ft %d" % [roundi(deco.next_stop * CaveLines.FEET / 10.0) * 10, deco.next_stop_minutes], 15, RED if broken else YELLOW)
	_text(Vector2(132, 92), "SURFACE IN %d min" % deco.minutes_to_surface, 13, YELLOW)


func _warning() -> String:
	var gas := diver.rebreather
	var seen := gas.voted_po2()
	if diver.depth() < diver.deco.ceiling() - 0.5 and gas.alarm < 2:
		return "ABOVE STOP DEPTH: GO DOWN"
	if gas.alarm == 0:
		return ""
	if seen < 0.4:
		return "LOW PO2"
	if seen > 1.6:
		return "HIGH PO2"
	if gas.cells_disagree():
		return "CELLS DISAGREE"
	if gas.scrubber_fraction() > 0.9:
		return "SCRUBBER NEARLY USED UP"
	if gas.oxygen.bar < Rebreather.RESERVE_BAR:
		return "OXYGEN CYLINDER LOW"
	if gas.diluent.bar < Rebreather.RESERVE_BAR:
		return "DILUENT CYLINDER LOW"
	if gas.battery < Rebreather.LOW_BATTERY:
		return "BATTERY LOW"
	return "PO2 OFF SETPOINT"
