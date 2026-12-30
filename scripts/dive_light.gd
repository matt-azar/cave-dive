class_name DiveLight
extends Node3D
## One hand-held light with a battery. It dims and flickers as the battery runs down.

var title := ""
var minutes := 180.0
## Brightness with a good battery, compared with the primary light.
var strength := 1.0
var on := false

var _spots: Array[SpotLight3D] = []
var _energies: Array[float] = []


func _init(label: String, battery_minutes: float, brightness: float) -> void:
	title = label
	minutes = battery_minutes
	strength = brightness


func add_spots(spots: Array) -> void:
	for spot: SpotLight3D in spots:
		_spots.append(spot)
		_energies.append(spot.light_energy)
		add_child(spot)


## Present brightness, 0 when off or flat.
func output() -> float:
	if not on or minutes <= 0.0:
		return 0.0
	var fading := lerpf(0.15, 1.0, clampf(minutes / 20.0, 0.0, 1.0))
	if minutes < 3.0:
		var time := Time.get_ticks_msec() / 1000.0
		fading *= 1.0 if sin(time * 23.0) + sin(time * 7.1) > -1.5 else 0.4
	return strength * fading


func _process(delta: float) -> void:
	if on:
		minutes = maxf(minutes - delta / 60.0, 0.0)
	var level := output() / strength
	visible = level > 0.0
	for i in _spots.size():
		_spots[i].light_energy = _energies[i] * level
