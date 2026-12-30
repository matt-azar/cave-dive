class_name PrepSketch
extends Control
## Drawings of the gear at each surface station. What is wrong shows here, without a label.

const STEEL := Color(0.62, 0.65, 0.67)
const BLACK_PART := Color(0.13, 0.14, 0.15)
const EDGE := Color(0.02, 0.02, 0.02)

var prep: PreDive
var station := ""


func _init(target: PreDive) -> void:
	prep = target
	custom_minimum_size = Vector2(300, 250)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	match station:
		"scrubber":
			_scrubber()
		"gases", "valves", "bailout":
			_cylinders()
		"lights":
			_lights()
		"negative", "positive", "prebreathe", "wing":
			_loop()
		"electronics", "calibrate":
			_cells()


func _box(rect: Rect2, color: Color, radius := 8) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = EDGE
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
	# A soft highlight down one side makes it read as a cylinder.
	draw_rect(Rect2(rect.position + Vector2(rect.size.x * 0.18, 8), Vector2(rect.size.x * 0.1, rect.size.y - 16)), Color(1, 1, 1, 0.13))


func _text(at: Vector2, text: String, points := 13, color := Color(0.75, 0.82, 0.84)) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _scrubber() -> void:
	# Lid, lifted clear, then the canister with its absorbent and the ring groove.
	_box(Rect2(60, 14, 160, 34), BLACK_PART)
	_text(Vector2(232, 36), "Lid")
	var groove := Rect2(66, 72, 148, 9)
	draw_rect(groove, Color(0.04, 0.04, 0.04))
	if prep.ring_seated:
		_ring(groove, Color(0.85, 0.36, 0.1))
	_text(Vector2(232, 81), "Groove")
	_box(Rect2(60, 82, 160, 150), Color(0.55, 0.62, 0.66, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Spent absorbent turns violet.
	var fresh := Color(0.93, 0.92, 0.88)
	var spent := Color(0.62, 0.53, 0.74)
	for i in 520:
		var at := Vector2(rng.randf_range(70, 210), rng.randf_range(94, 224))
		var used := not prep.absorbent_fresh and rng.randf() < 0.85
		draw_circle(at, rng.randf_range(2.6, 4.2), (spent if used else fresh).darkened(rng.randf_range(0.0, 0.22)))
	_text(Vector2(232, 160), "Absorbent")


func _ring(at: Rect2, color: Color) -> void:
	draw_rect(Rect2(at.position + Vector2(0, 1.5), Vector2(at.size.x, 6)), color)


func _cylinders() -> void:
	var colors := [Color(0.16, 0.42, 0.24), Color(0.72, 0.66, 0.2), STEEL]
	var tanks := prep.cylinders()
	for i in 3:
		var tank := tanks[i]
		var wide := 76.0 if i == 2 else 58.0
		var tall := 176.0 if i == 2 else 140.0
		var x := 16.0 + i * 92.0
		var top := 238.0 - tall
		_box(Rect2(x, top, wide, tall), colors[i], 20)
		draw_rect(Rect2(x + wide * 0.5 - 7, top - 14, 14, 16), STEEL.darkened(0.2))
		# The knob's handle lies across the valve when shut and in line when open.
		var center := Vector2(x + wide * 0.5, top - 22)
		draw_circle(center, 13, BLACK_PART, true, -1.0, true)
		var handle := Vector2(0, 10) if tank.open else Vector2(10, 0)
		draw_line(center - handle, center + handle, Color(0.9, 0.9, 0.9), 4.0, true)
		draw_rect(Rect2(x + 3, top + tall * 0.42, wide - 6, 34), Color(0.93, 0.92, 0.86))
		_text(Vector2(x + 6, top + tall * 0.42 + 15), tank.name.to_upper(), 11, Color(0.1, 0.1, 0.1))
		_text(Vector2(x + 6, top + tall * 0.42 + 29), tank.label, 11, Color(0.1, 0.1, 0.1))


func _lights() -> void:
	var names := ["Primary", "Backup 1", "Backup 2"]
	for i in 3:
		var lamp := prep.lamps[i]
		var y := 28.0 + i * 76.0
		var long := 120.0 if i == 0 else 84.0
		var thick := 38.0 if i == 0 else 26.0
		var glow := lamp.output()
		if glow > 0.0:
			var beam := Color(1.0, 0.97, 0.8, 0.12 + 0.4 * sqrt(glow))
			var mouth := Vector2(40 + long, y + 19)
			draw_colored_polygon(PackedVector2Array([mouth - Vector2(0, thick * 0.4), mouth + Vector2(110, -34), mouth + Vector2(110, 34), mouth + Vector2(0, thick * 0.4)]), beam)
		_box(Rect2(40, y + 19 - thick * 0.5, long, thick), BLACK_PART)
		draw_circle(Vector2(40 + long, y + 19), thick * 0.42, Color(1.0, 0.98, 0.85).darkened(0.65 * (1.0 - sqrt(glow))), true, -1.0, true)
		_text(Vector2(40, y - 4), names[i])


func _loop() -> void:
	# Two counterlungs that swell and shrink, hoses, and the mouthpiece.
	var swell := 1.0 + clampf(prep.loop_mbar / 40.0, -1.0, 1.0) * 0.28
	if prep.prebreathing:
		swell += 0.12 * sin(Time.get_ticks_msec() / 260.0)
	var hose := Color(0.2, 0.21, 0.22)
	for side: float in [-1.0, 1.0]:
		var path := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			path.append(Vector2(150 + side * (18 + sin(t * PI) * 78 + t * 30), 60 + t * 80 - sin(t * PI) * 34))
		draw_polyline(path, EDGE, 21.0, true)
		draw_polyline(path, hose, 17.0, true)
		for i in range(1, 24):
			var across := (path[i + 1] - path[i - 1]).orthogonal().normalized() * 9.0
			draw_line(path[i] - across, path[i] + across, EDGE, 1.5, true)
		var half := Vector2(34, 52) * Vector2(swell, lerpf(1.0, swell, 0.4))
		_box(Rect2(Vector2(150 + side * 50, 188) - half, half * 2.0), Color(0.11, 0.17, 0.22), 26)
	_box(Rect2(128, 44, 44, 32), BLACK_PART, 6)
	var turn := Vector2(9, 0) if prep.mouthpiece_closed else Vector2(0, 9)
	draw_line(Vector2(150, 60) - turn, Vector2(150, 60) + turn, Color(0.95, 0.75, 0.15), 5.0, true)
	_text(Vector2(102, 30), "Mouthpiece " + ("closed" if prep.mouthpiece_closed else "open"))


func _cells() -> void:
	var live := prep.gas.powered
	for i in 3:
		var x := 24.0 + i * 88.0
		_box(Rect2(x, 60, 68, 78), Color(0.75, 0.76, 0.72), 6)
		draw_circle(Vector2(x + 34, 88), 19, Color(0.86, 0.68, 0.28), true, -1.0, true)
		draw_circle(Vector2(x + 34, 88), 19, EDGE, false, 2.0, true)
		_text(Vector2(x + 12, 130), "CELL %d" % (i + 1), 12, Color(0.1, 0.1, 0.1))
		_text(Vector2(x + 6, 172), "%.1f mV" % prep.gas.cells[i].millivolts() if live else "--", 18, Color.WHITE)
	_text(Vector2(24, 206), "A good cell gives 48 to 55 mV in pure oxygen,")
	_text(Vector2(24, 224), "and 9 to 12 mV in air.")
