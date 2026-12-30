extends Node3D
## Silt checks, run without a window:
##   godot --headless --fixed-fps 60 --path . res://tests/test_silt.tscn

var failures := 0


func _ready() -> void:
	Engine.max_fps = 0
	var cave := Cave.new()
	add_child(cave)
	var results := {}
	for mode in ["frog", "flutter", "resting on the floor"]:
		var diver := Diver.new()
		diver.position = CaveLayout.RIGHT[7][0]
		diver.flow = cave.flow
		add_child(diver)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var ray := PhysicsRayQueryParameters3D.create(diver.position, diver.position + Vector3.DOWN * 12.0)
		ray.exclude = diver.body_rids()
		var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		diver.position.y = ground.position.y + (0.3 if mode.begins_with("rest") else 0.8)
		diver.place(diver.global_transform)
		var silt := Silt.new(diver)
		add_child(silt)
		diver.kick = 0.0 if mode.begins_with("rest") else 1.0
		diver.fast = mode == "flutter"
		if diver.kick == 0.0:
			diver.vent = true
		var from := diver.position
		for i in 5 * 60:
			await get_tree().physics_frame
		results[mode] = silt.total_mass()
		print("      %s: %.2f stirred, density behind %.2f per meter" % [mode, results[mode], silt.density_at(from + Vector3(0, -0.5, 0.5))])
		silt.free()
		diver.free()
	_check(results.flutter > results.frog * 10.0, "a flutter kick stirs far more silt than a frog kick")
	_check(results["resting on the floor"] > 0.1, "touching the floor stirs silt")
	print("FAILED: %d" % failures if failures else "ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", text])
	if not ok:
		failures += 1
