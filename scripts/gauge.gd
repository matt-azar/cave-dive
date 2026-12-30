class_name Gauge
extends Control
## A round dial with a needle, used for cylinder pressures and the loop test.

var title := ""
var unit := "psi"
var low := 0.0
var high := 4000.0
## Values below this are marked red. Leave at low for none.
var red_below := 0.0
var major := 1000.0
var value := 0.0:
	set(next):
		value = next
		queue_redraw()

var _needle := 0.0


func _init(label := "", side := 128.0) -> void:
	title = label
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size


func _process(delta: float) -> void:
	var next := lerpf(_needle, value, 1.0 - exp(-10.0 * delta))
	if absf(next - _needle) > (high - low) * 0.0002:
		_needle = next
		queue_redraw()


func _angle(at: float) -> float:
	return remap(clampf(at, low, high), low, high, PI * 0.75, PI * 2.25)


func _draw() -> void:
	var middle := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var font := get_theme_default_font()
	draw_circle(middle, r, Color(0.05, 0.055, 0.06), true, -1.0, true)
	draw_circle(middle, r * 0.95, Color(0.42, 0.44, 0.45), false, r * 0.05, true)
	draw_circle(middle, r * 0.88, Color(0.9, 0.9, 0.86), true, -1.0, true)
	if red_below > low:
		draw_arc(middle, r * 0.8, _angle(low), _angle(red_below), 24, Color(0.75, 0.12, 0.1), r * 0.08, true)
	var ticks := roundi((high - low) / major) * 5
	for i in ticks + 1:
		var at := low + i * major / 5.0
		var out := Vector2.from_angle(_angle(at))
		var long := i % 5 == 0
		draw_line(middle + out * r * (0.68 if long else 0.76), middle + out * r * 0.84, Color.BLACK, 1.6 if long else 0.8, true)
		if long:
			var text := str(roundi(at / 100.0 if high > 999.0 else at))
			var font_size := roundi(r * 0.17)
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			draw_string(font, middle + out * r * 0.55 + Vector2(-wide.x * 0.5, wide.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.1, 0.1, 0.1))
	var small := roundi(r * 0.17)
	for line in [[title, 0.42], [unit + (" x100" if high > 999.0 else ""), 0.62]]:
		var wide := font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		draw_string(font, middle + Vector2(-wide * 0.5, r * line[1]), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(0.15, 0.15, 0.15))
	var tip := Vector2.from_angle(_angle(_needle))
	draw_line(middle - tip * r * 0.16, middle + tip * r * 0.76, Color(0.65, 0.08, 0.06), r * 0.045, true)
	draw_circle(middle, r * 0.08, Color(0.1, 0.1, 0.1), true, -1.0, true)
