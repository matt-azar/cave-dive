class_name DiverBody
extends RefCounted
## The diver's physiology: effort, breathing, stress, and what bad gas does.
## Low oxygen gives no warning, as in real life. Carbon dioxide creeps up as breathlessness.

signal breath_started(inhale: bool, seconds: float)
## The diver passed out. cause is one of "hypoxia", "hyperoxia", "co2" or "drowning".
signal blacked_out(cause: String)

const REST_RATE := 10.0
const WORK_RATE := 24.0

## 0 resting, 1 working hard. Rises and falls slowly, like breathing does.
var exertion := 0.0
## 0 calm, 1 panicking. Set by what is going wrong around the diver.
var stress := 0.0
## Carbon dioxide in the blood. 0.3 is breathless, 0.6 air hunger, 1 is unconscious.
var co2 := 0.0
## Oxygen toxicity. Seizures come near 1 while PO2 is high.
var cns := 0.0
var conscious := true
## Seconds without anything to breathe.
var breathless := 0.0
## Reasons for the present stress, strongest first, for the dive log.
var worries := {}

var _starved := 0.0
var _inhaling := false
var _breath_age := 0.0
var _breath_length := 2.0


## Oxygen burned, in liters per minute.
func burn() -> float:
	return lerpf(0.5, 2.2, exertion) * (1.0 + 0.25 * stress)


## Breaths per minute.
func breathing_rate() -> float:
	return lerpf(REST_RATE, WORK_RATE, exertion) * (1.0 + 0.5 * stress) + 16.0 * minf(co2, 1.0)


## Liters per minute moved by the lungs.
func ventilation() -> float:
	return breathing_rate() * lerpf(1.4, 2.1, clampf(maxf(maxf(exertion, stress), co2), 0.0, 1.0))


## How strongly the view narrows, 0 to 1.
func tunnel() -> float:
	return clampf(maxf(maxf(smoothstep(0.35, 1.0, co2), _starved ** 6), breathless / 50.0), 0.0, 1.0)


## work is the present effort, squeeze is rock pressing on the chest.
func step(delta: float, work: float, squeeze: float, gas: Rebreather) -> void:
	if not conscious:
		return
	exertion = _toward(exertion, work, 14.0, 30.0, delta)
	var worry := 0.0
	for reason in worries:
		worry += worries[reason]
	stress = _toward(stress, clampf(worry + co2 * 0.6, 0.0, 1.0), 10.0, 45.0, delta)
	_breathe(delta, squeeze)

	var po2 := gas.inspired_po2()
	breathless = breathless + delta if po2 < 0.0 else maxf(breathless - delta * 4.0, 0.0)
	# Hard work alone can also raise carbon dioxide a little.
	var target := gas.inspired_co2 / 0.035 + maxf(exertion - 0.8, 0.0) * 0.8 + squeeze * 0.1
	co2 = _toward(co2, target, 80.0, 260.0, delta)
	if po2 >= 0.0:
		_starved = clampf(_starved + (delta / lerpf(15.0, 90.0, clampf((po2 - 0.08) / 0.08, 0.0, 1.0)) if po2 < 0.16 else -delta / 10.0), 0.0, 1.0)
		cns = maxf(cns + delta / 60.0 / _oxygen_limit(po2) if po2 > 0.5 else cns - delta / 7200.0, 0.0)

	if _starved >= 1.0:
		_pass_out("hypoxia")
	elif cns >= 1.0 and po2 > 1.4:
		_pass_out("hyperoxia")
	elif co2 >= 1.05:
		_pass_out("co2")
	elif breathless > 50.0 - 20.0 * stress:
		_pass_out("drowning")


## NOAA single-exposure limit in minutes, extended above 1.6 bar where it falls off quickly.
static func _oxygen_limit(po2: float) -> float:
	if po2 > 1.6:
		return 45.0 * exp(-(po2 - 1.6) * 2.0)
	var table := [[0.5, 900.0], [0.7, 570.0], [0.9, 360.0], [1.1, 240.0], [1.3, 180.0], [1.4, 150.0], [1.5, 120.0], [1.6, 45.0]]
	for i in range(1, table.size()):
		if po2 <= table[i][0]:
			return remap(po2, table[i - 1][0], table[i][0], table[i - 1][1], table[i][1])
	return 45.0


func _breathe(delta: float, squeeze: float) -> void:
	_breath_age += delta
	if _breath_age < _breath_length:
		return
	_breath_age = 0.0
	_inhaling = not _inhaling
	# In for 45% of the cycle, then out for 55%. Rock against the chest makes breaths short.
	_breath_length = 60.0 / breathing_rate() / (1.0 + squeeze * 0.5) * (0.45 if _inhaling else 0.55)
	breath_started.emit(_inhaling, _breath_length)


func _pass_out(cause: String) -> void:
	conscious = false
	blacked_out.emit(cause)


static func _toward(value: float, target: float, up: float, down: float, delta: float) -> float:
	return lerpf(value, target, 1.0 - exp(-delta / (up if target > value else down)))
