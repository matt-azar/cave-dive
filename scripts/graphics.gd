class_name Graphics
extends Node
## Keeps the frame rate steady and the graphics card cool. The 3D view starts at 900 lines at
## most and is scaled up to the window. If the card still can't keep up, it steps down.

const MAX_LINES := 900.0
const MAX_FPS := 60
const COOL_FPS := 30
const MIN_SCALE := 0.33
## A 60 fps frame lasts 16.7 ms. Stay below that with room to spare.
const TARGET_MS := 13.0
## Getting a large frame to the screen also costs time that the card's own timer misses,
## so a frame rate this far below the cap counts as falling behind too.
const SLOW := 0.92

var _average := 0.0
var _frame := 1.0 / MAX_FPS
var _wait := 4.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# With v-sync, a laptop that passes 4K frames between two graphics cards shows each frame
	# twice and drops to 30 fps. Measured on dellpc, where mailbox mode isn't available either.
	# The cap keeps the card from running flat out. Desktops that compose windows don't tear.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = MAX_FPS
	get_window().size_changed.connect(_fit_window)
	_fit_window()


func _fit_window() -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = clampf(MAX_LINES / get_window().size.y, MIN_SCALE, 1.0)
	_restart_timer()


func _process(delta: float) -> void:
	Engine.max_fps = COOL_FPS if Settings.of("run_cooler") else MAX_FPS
	var viewport := get_viewport()
	var spent := RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
	_average = spent if _average == 0.0 else lerpf(_average, spent, 0.03)
	_frame = lerpf(_frame, minf(delta, 0.1), 0.02)
	_wait -= delta
	if _wait > 0.0 or viewport.scaling_3d_scale <= MIN_SCALE:
		return
	# A slow frame rate with an idle card is the processor's doing, and fewer pixels won't help.
	var behind := _frame > 1.0 / (Engine.max_fps * SLOW) and _average > TARGET_MS * 0.5
	if _average < TARGET_MS and not behind:
		return
	# Changing the scale costs a frame, so do it rarely and never step back up.
	viewport.scaling_3d_scale = maxf(viewport.scaling_3d_scale * 0.85, MIN_SCALE)
	print("Graphics: %.1f ms per frame, 3D scale now %.2f" % [_average, viewport.scaling_3d_scale])
	_restart_timer()


func _restart_timer() -> void:
	_average = 0.0
	_frame = 1.0 / Engine.max_fps
	_wait = 4.0
