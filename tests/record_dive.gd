extends Node3D
## Swims a scripted dive in real time and saves the sound, with a time for each event:
##   godot --headless --path . res://tests/record_dive.tscn -- /tmp/dive.wav
## Add names from SCENES to record only those. Separate runs can go side by side.

const SCENES: Array[String] = ["swim", "wing", "tight", "bailout"]

var diver := Diver.new()
var sound := DiveAudio.new(diver)
var recorder := AudioEffectRecord.new()
var clock := 0.0


func _ready() -> void:
	seed(1)
	var cave := Cave.new()
	add_child(cave)
	diver.flow = cave.flow
	diver.look_toward(CaveLayout.START_LOOK)
	diver.position = CaveLayout.START
	add_child(diver)
	add_child(sound)
	AudioServer.add_bus_effect(0, recorder)
	await get_tree().physics_frame
	recorder.set_recording_active(true)
	clock = 0.0

	var args := OS.get_cmdline_user_args()
	var path := args[0] if args else "user://dive.wav"
	for scene in args.slice(1) if args.size() > 1 else SCENES:
		await call(scene)

	recorder.set_recording_active(false)
	print("Saved ", path, " ", error_string(recorder.get_recording().save_to_wav(path)))
	get_tree().quit()


func swim() -> void:
	await _part("resting at the surface", 8)
	_place(CaveLayout.GALLERY[0])
	await _part("resting in the Gallery, 18 m", 18)
	sound.light_switch()
	diver.kick = 1.0
	await _part("light switch, then frog kick", 12)
	diver.fast = true
	await _part("flutter kick", 10)
	diver.kick = 0.0
	diver.fast = false


func wing() -> void:
	_place(CaveLayout.GALLERY[0])
	await _part("hover", 3)
	diver.vent = true
	await _part("vent the wing", 1.5)
	diver.vent = false
	await _part("sinking", 6)
	diver.inflate = true
	await _part("fill the wing", 4)
	diver.inflate = false
	await _part("rising", 8)


func tight() -> void:
	diver.look_toward(Vector3.FORWARD)
	_place(CaveLayout.MAIN[10][0])
	diver.pull = true
	diver.kick = 1.0
	await _part("pulling through the Lips against the flow", 10)
	diver.pull = false
	diver.kick = 0.0
	var squeeze := CaveLayout.WHITE_ROOM
	diver.look_toward(squeeze[2][0] - squeeze[0][0])
	_place(squeeze[0][0].lerp(squeeze[1][0], 0.7))
	diver.pull = true
	diver.kick = 1.0
	await _part("working through the White Room squeeze", 28)
	diver.pull = false
	diver.kick = 0.0


func bailout() -> void:
	_place(CaveLayout.GALLERY[0])
	sound.bailed_out = true
	await _part("bailed out to open circuit", 14)
	sound.bailed_out = false


func _process(delta: float) -> void:
	clock += delta


func _place(at: Vector3) -> void:
	diver.place(Transform3D(diver.look_basis(), at))
	sound.moved()


func _part(label: String, seconds: float) -> void:
	var hardest := 0.0
	print("%5.1f  %s" % [clock, label])
	for i in int(seconds * 60):
		await get_tree().physics_frame
		hardest = maxf(hardest, diver.contact.squeeze)
	print("       squeeze up to %.2f, exertion %.2f" % [hardest, sound.exertion])
