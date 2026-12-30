class_name Graphics
extends Node
## Keeps the frame rate steady and the graphics card cool. The 3D view starts at 1080 lines at
## most and is scaled up to the window. If the card still can't keep up, it steps down.

const MAX_LINES := 1080.0
const MAX_FPS := 60
const MIN_SCALE := 0.33
## A 60 fps frame lasts 16.7 ms. Stay below that with room to spare.
const TARGET_MS := 13.0

var _average := 0.0
var _wait := 3.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Plain v-sync drops to 30 fps when a frame reaches the screen a moment late, which happens
	# on laptops that pass 4K frames between two graphics cards. Mailbox mode shows the newest
	# finished frame instead, without tearing. The cap keeps the card from running flat out.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)
	Engine.max_fps = MAX_FPS
	get_window().size_changed.connect(_fit_window)
	_fit_window()


func _fit_window() -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = clampf(MAX_LINES / get_window().size.y, MIN_SCALE, 1.0)
	_average = 0.0
	_wait = 3.0


func _process(delta: float) -> void:
	var viewport := get_viewport()
	var spent := RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
	_average = spent if _average == 0.0 else lerpf(_average, spent, 0.03)
	_wait -= delta
	if _wait > 0.0 or _average < TARGET_MS or viewport.scaling_3d_scale <= MIN_SCALE:
		return
	# Changing the scale costs a frame, so do it rarely and never step back up.
	viewport.scaling_3d_scale = maxf(viewport.scaling_3d_scale * 0.85, MIN_SCALE)
	print("Graphics: %.1f ms per frame, 3D scale now %.2f" % [_average, viewport.scaling_3d_scale])
	_average = 0.0
	_wait = 3.0
