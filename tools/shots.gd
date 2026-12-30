extends Node
## Saves pictures of set scenes for checking visuals without playing:
##   godot --fixed-fps 60 --path . res://tools/shots.tscn -- <output folder> [scene ...]

var main: Node3D
var diver: Diver


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args else "user://"
	var scenes := {
		"silt_trail": _silt_trail,
		"silt_out": _silt_out,
	}
	for title: String in scenes:
		if args.size() > 1 and not title in args.slice(1):
			continue
		main = load("res://main.tscn").instantiate()
		add_child(main)
		main.hud.visible = false
		main.set_process(false)
		diver = main.diver
		RenderingServer.render_loop_enabled = false
		await scenes[title].call()
		# Volumetric fog and lights need several frames to settle.
		RenderingServer.render_loop_enabled = true
		for i in 12:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))
		print("saved ", title)
		main.free()
	get_tree().quit()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame


func _place(at: Vector3, toward: Vector3) -> void:
	diver.look_toward(toward)
	diver.place(Transform3D(diver.look_basis(), at))


## Low over the Big Room floor, looking back at a trail left by flutter kicks.
func _silt_trail() -> void:
	var at: Vector3 = CaveLayout.RIGHT[7][0]
	_place(at + Vector3.DOWN * 2.6, Vector3.FORWARD)
	diver.kick = 1.0
	diver.fast = true
	await _wait(6)
	diver.kick = 0.0
	_place(diver.position + Vector3.UP * 0.6 + Vector3.FORWARD, Vector3(-0.25, -0.25, 1))
	await _wait(1.5)


func _silt_out() -> void:
	await _silt_trail()
	_place(main.silt._clouds[6].at + Vector3.BACK * 1.2, Vector3.FORWARD)
	await _wait(2)
