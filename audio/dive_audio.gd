class_name DiveAudio
extends Node
## Every sound the diver hears. It only listens: it reads the diver and never changes it.
##
## Water carries sound to both ears almost at once, so a diver can't tell where a sound comes
## from. Everything is therefore played centered. The size of the passage sets the echo.
##
## A rebreather is quiet: no exhaust bubbles, only the breathing loop, its valves, and gas
## being added. Bubbles mean the wing or loop is venting, or that the diver has bailed out.

const FOLDER := "res://audio/sounds/"
const LOOPS := {
	"loop_in": "Gear", "loop_out": "Gear", "bailout_in": "Gear", "wing_fill": "Gear",
	"bailout_out": "Water", "wing_dump": "Water", "water_flow": "Water",
	"scrape": "Water", "cave_room": "Water", "surface": "Gear",
	"scrape_hard": "Gear",
}
const SILENT := 0.0005

@export_range(0.0, 1.0) var volume := 1.0

var diver: Diver
## Open circuit: regulator hiss and exhaust bubbles replace the quiet loop.
var bailed_out := false
## 0 resting, 1 breathing as hard as possible, from work, stress or carbon dioxide.
var exertion := 0.0

var _players := {}
var _levels := {}
var _streams := {}
var _muffles := {}
var _reverb := AudioEffectReverb.new()
var _inhaling := false
var _breath_length := 1.0
var _breath_age := 10.0
var _next_knock := 0.0
var _last_push := 0.0
var _last_bump := 0.0
var _grind := 0.0
var _since_bump := 1.0
var _was_filling := false
var _since_diluent := 1.0
var _since_vent := 3.0
var _next_alarm := 0.0
var _room := 3.0
var _ray_index := 0


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	_make_buses()
	_listen()
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".wav"):
			_streams[file.get_basename()] = load(FOLDER + file)
	for sound: String in LOOPS:
		var stream: AudioStreamWAV = _streams[sound + "_loop"]
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = LOOPS[sound]
		player.volume_linear = 0.0
		add_child(player)
		player.play(randf() * stream.get_length())
		_players[sound] = player
		_levels[sound] = 0.0


func _listen() -> void:
	diver.body.breath_started.connect(breath)
	var gas := diver.rebreather
	gas.solenoid_fired.connect(func(_liters: float) -> void: solenoid())
	gas.gas_added.connect(func(kind: String, _liters: float, _auto: bool) -> void:
		if kind == "oxygen":
			oxygen_add()
		elif _since_diluent > 0.45:
			_since_diluent = 0.0
			diluent_add())
	gas.loop_vented.connect(func(_liters: float) -> void:
		if _since_vent > 2.0:
			_since_vent = 0.0
			loop_vent())
	gas.bailout_changed.connect(func(open: bool) -> void:
		bailed_out = open
		valve_turn())
	gas.valve_turned.connect(func(_valve: String, _open: bool) -> void: valve_turn())
	gas.alarm_changed.connect(func(_level: int) -> void: _next_alarm = 0.0)


func _exit_tree() -> void:
	for bus in ["Gear", "Water"]:
		AudioServer.remove_bus(AudioServer.get_bus_index(bus))


## Gear touches the diver, so it is heard clearly through the body. Water is everything
## outside: duller, and echoing off the rock.
func _make_buses() -> void:
	for bus in ["Gear", "Water"]:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Master")
		var muffle := AudioEffectLowPassFilter.new()
		muffle.resonance = 0.3
		_muffles[bus] = muffle
		AudioServer.add_bus_effect(index, muffle)
		# The quiet parts are the point, so lift everything and catch only the loudest peaks.
		AudioServer.set_bus_volume_db(index, 6.0)
	_reverb.damping = 0.75
	_reverb.hipass = 0.05
	_reverb.predelay_msec = 20.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Water"), _reverb)
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


## One pulse of oxygen into the loop.
func solenoid() -> void:
	_play("solenoid", 2, 0.22, "Gear")


## Diluent added to the loop to keep its volume up while descending.
func diluent_add() -> void:
	_play("diluent_add", 0, 0.4, "Gear")


## Expanding loop gas let out past the mask or mouthpiece while ascending.
func loop_vent() -> void:
	_play("bubble_burst", 2, 0.5, "Water", _bubble_pitch())


## Manual or automatic oxygen beyond the solenoid: a short button press and jet.
func oxygen_add() -> void:
	_play("button", 0, 0.25, "Gear")
	_play("solenoid", 2, 0.16, "Gear", 0.9)


## Starts one half of a breath, lasting the given time.
func breath(inhale: bool, length: float) -> void:
	_inhaling = inhale
	_breath_length = maxf(length, 0.2)
	_breath_age = 0.0
	if not bailed_out:
		_play("valve_flap", 2, 0.1, "Gear")


## Cylinder valve or bailout switch being turned.
func valve_turn() -> void:
	_play("valve_turn", 0, 0.4, "Gear")


## Handset alarm: 1 warning, 2 critical.
func alarm(level: int) -> void:
	if level > 0:
		_play("alarm", 2, 0.3, "Gear", 1.0, level)


## A critical alarm repeats often. A warning beeps now and then.
func _alarm(delta: float) -> void:
	_next_alarm -= delta
	if diver.rebreather.alarm > 0 and _next_alarm <= 0.0:
		_next_alarm = 4.0 if diver.rebreather.alarm == 2 else 25.0
		alarm(diver.rebreather.alarm)


func light_switch() -> void:
	_play("light_switch", 0, 0.35, "Gear")



func _physics_process(delta: float) -> void:
	_breathe(delta)
	_since_diluent += delta
	_since_vent += delta
	_alarm(delta)
	_swim()
	_wing()
	_touch_rock(delta)
	_feel_room(delta)
	_at_surface(delta)
	_mix(delta)


func _breathe(delta: float) -> void:
	var squeeze := diver.contact.squeeze
	exertion = clampf(maxf(diver.body.exertion, maxf(diver.body.stress * 0.8, diver.body.co2 * 1.2)), 0.0, 1.0)
	_breath_age += delta
	var t := clampf(_breath_age / _breath_length / 0.88, 0.0, 1.0)
	# Exhaling starts quickly and tails off.
	var flow := pow(sin(PI * (t if _inhaling else pow(t, 0.7))), 1.4)
	# A pressed chest can't move gas smoothly, so the flow shudders.
	flow *= 1.0 - squeeze * 0.35 * (0.5 + 0.5 * sin(_breath_age * 31.0))
	flow *= clampf(lerpf(0.45, 1.0, exertion) + squeeze * 0.35, 0.0, 1.2)
	var into := flow if _inhaling else 0.0
	var out := 0.0 if _inhaling else flow
	var tight := squeeze * 0.15
	_set_loop("loop_in", 0.0 if bailed_out else into * 0.42, 0.9 + 0.2 * into + tight)
	_set_loop("loop_out", 0.0 if bailed_out else out * 0.42, 0.9 + 0.16 * out + tight)
	_set_loop("bailout_in", into * 1.5 if bailed_out else 0.0, 0.95 + 0.12 * into)
	_set_loop("bailout_out", out * 3.2 if bailed_out else 0.0, _bubble_pitch())


func _swim() -> void:
	# Pulling along the rock also counts as a push, but uses the hands.
	var pulling := diver.pull and diver.rock_in_reach
	if diver.push > 0.76 and _last_push <= 0.76 and not pulling:
		_play("fin", 3, 0.7 if diver.fast else 0.45, "Water")
	_last_push = diver.push
	# Water moving past the diver, and the spring itself moving past the rock.
	var speed := maxf((diver.linear_velocity - diver.current).length(), diver.current.length() * 0.8)
	_set_loop("water_flow", clampf(speed * speed * 0.5, 0.0, 0.45), 0.85 + 0.3 * minf(speed, 1.2))


func _wing() -> void:
	var gas := diver.buoyancy.volume(diver.depth())
	var full := gas > diver.buoyancy.max_volume - 0.01
	if diver.inflate and not _was_filling:
		_play("button", 0, 0.3, "Gear")
	_was_filling = diver.inflate
	_set_loop("wing_fill", 0.4 if diver.wing_flowing else 0.0)
	# The over-pressure valve bubbles when the wing is full.
	var venting := (diver.vent and gas > 0.01) or (full and diver.wing_flowing)
	_set_loop("wing_dump", 1.4 if venting else 0.0, _bubble_pitch())


## Suit and gear on rock, driven by BodyContact: squeeze is how hard the rock presses,
## scrape is that pressure times speed.
func _touch_rock(delta: float) -> void:
	_since_bump += delta
	if diver.bump > _last_bump + 0.02 and _since_bump > 0.3:
		_since_bump = 0.0
		_play("bump", 3, clampf(diver.bump * 1.6, 0.12, 0.9), "Water")
	_last_bump = diver.bump

	_grind = lerpf(_grind, clampf(diver.contact.scrape / 45.0, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	# Light contact is fabric on limestone. Pressed harder, harness and steel join in.
	var hard := diver.contact.squeeze
	var hands := 0.18 * diver.push if diver.pull and diver.rock_in_reach else 0.0
	_set_loop("scrape", maxf(sqrt(_grind) * 0.5, hands), 0.85 + 0.3 * _grind)
	_set_loop("scrape_hard", sqrt(_grind) * hard, 0.85 + 0.3 * _grind)
	# Cylinders and rings knock while the diver works through, not while lying still.
	_next_knock -= delta * hard * sqrt(_grind)
	if _next_knock <= 0.0:
		_next_knock = randf_range(0.15, 0.7)
		if hard > 0.1:
			_play("knock", 3, 0.1 + 0.4 * hard, "Gear")


## With the head out of the water, gear sounds sharp and small waves lap at the diver.
func _at_surface(delta: float) -> void:
	var head := diver.global_transform * Vector3(0.0, 0.06, -0.72)
	var above := clampf(head.y / 0.1 + 0.5, 0.0, 1.0)
	var blend := 1.0 - exp(-delta * 12.0)
	_muffles.Gear.cutoff_hz = lerpf(_muffles.Gear.cutoff_hz, lerpf(3800.0, 16000.0, above), blend)
	_muffles.Water.cutoff_hz = lerpf(_muffles.Water.cutoff_hz, lerpf(1500.0, 5000.0, above), blend)
	_set_loop("cave_room", 0.12 * (1.0 - above))
	# Waves are also heard faintly from just below.
	_set_loop("surface", maxf(above, 0.3 * clampf(1.0 + head.y / 3.0, 0.0, 1.0)) * 0.35)


## Measures the passage, one direction per frame, and sets the echo to match.
func _feel_room(delta: float) -> void:
	_ray_index += 1
	var direction := Basis.from_euler(Vector3(_ray_index * 2.4, _ray_index * 1.7, 0.0)).z
	var from := diver.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 25.0)
	query.exclude = diver.body_rids()
	var hit := diver.get_world_3d().direct_space_state.intersect_ray(query)
	var distance: float = from.distance_to(hit.position) if hit else 25.0
	_room = lerpf(_room, distance, 1.0 - exp(-delta * 1.2))
	var size := clampf(_room / 10.0, 0.0, 1.0)
	_reverb.room_size = lerpf(0.25, 0.9, size)
	_reverb.wet = lerpf(0.12, 0.4, size)


## Bubbles are stiffer under pressure, so they ring higher with depth.
func _bubble_pitch() -> float:
	return clampf(sqrt(Buoyancy.pressure(diver.depth()) ), 1.0, 2.0)


func _set_loop(sound: String, level: float, pitch := 1.0) -> void:
	_levels[sound] = level
	_players[sound].pitch_scale = pitch


## Fades each loop toward its level so nothing clicks on or off.
func _mix(delta: float) -> void:
	for sound: String in _players:
		var player: AudioStreamPlayer = _players[sound]
		var level := lerpf(player.volume_linear, _levels[sound] * volume, 1.0 - exp(-delta * 18.0))
		player.volume_linear = level
		# A silent loop still costs mixing time.
		player.stream_paused = level < SILENT and _levels[sound] < SILENT


## Plays a one-shot. With variants, picks one of name_1 to name_N,
## unless a variant is given.
func _play(sound: String, variants: int, level: float, bus: String, pitch := 1.0, variant := 0) -> void:
	var player := AudioStreamPlayer.new()
	if variants > 0:
		sound += "_%d" % (variant if variant > 0 else randi_range(1, variants))
	player.stream = _streams[sound]
	player.bus = bus
	player.volume_linear = level * volume * randf_range(0.85, 1.0)
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
