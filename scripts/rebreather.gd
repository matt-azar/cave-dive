class_name Rebreather
extends RefCounted
## Closed-circuit rebreather. The loop holds oxygen and inert gas, counted in liters at
## surface pressure. The diver burns oxygen, the solenoid replaces it, and diluent keeps the
## loop full on descent. Nothing here is scripted: a shut valve or a bad cell plays out
## through the same gas math as a normal dive.
## Numbers come from docs/references/rebreather-checks.md and rebreather-failures.md.

signal solenoid_fired(liters: float)
signal gas_added(gas: String, liters: float, automatic: bool)
signal loop_vented(liters: float)
signal bailout_changed(open: bool)
signal valve_turned(valve: String, open: bool)
signal alarm_changed(level: int)

## Loop volume in liters at depth, lungs included.
const LOOP_FULL := 7.0
const LOOP_NORMAL := 6.0
## The automatic diluent valve fires when a breath would bottom out the loop.
const LOOP_LOW := 5.0
## Below this there isn't enough gas for a breath.
const LOOP_EMPTY := 2.8
const LOW_SETPOINT := 0.7
const HIGH_SETPOINT := 1.3
## Switching to the high setpoint too early would let PO2 spike on the way down.
const SWITCH_DEPTH := 20.0
const SOLENOID_INTERVAL := 6.0
## Flow through a valve stuck open, in liters per second.
const STUCK_OXYGEN := 0.25
const STUCK_DILUENT := 2.5
const LOW_BATTERY := 20.0
const OXYGEN_BUTTON := 1.5
const DILUENT_BUTTON := 7.0
## Carbon dioxide the scrubber can absorb, in liters: 168 minutes of hard work.
const SCRUBBER_LIFE := 270.0
const RESERVE_BAR := 70.0
## Liters of water in the loop that make it impossible to breathe.
const FLOODED := 3.0
const EXHALED_CO2 := 0.055

var oxygen := Cylinder.new("Oxygen", "O2 100%", 1.0, 3.0, 200.0)
var diluent := Cylinder.new("Diluent", "AIR 21%", 0.21, 3.0, 200.0)
var bailout := Cylinder.new("Bailout", "EAN 32%", 0.32, 11.1, 207.0)
var cells: Array[Cell] = [Cell.new(), Cell.new(), Cell.new()]

var powered := true
## Minutes of battery left. The handset warns at 20.
var battery := 600.0
## A solenoid that already sticks at the surface fails later in the dive.
var solenoid_worn := false
## "shut" or "open" once the solenoid has failed.
var solenoid_stuck := ""
## The automatic diluent valve is jammed open.
var diluent_stuck := false
## The unit holds PO2 by itself. When off, the diver adds all oxygen by hand.
var automatic := true
var on_bailout := false
## Buttons, held by the player.
var add_oxygen := false
var add_diluent := false

var loop_oxygen := LOOP_NORMAL * 0.21
var loop_inert := LOOP_NORMAL * 0.79
var scrubber_used := 0.0
## Share of exhaled gas that slips past the absorbent. 1 with no scrubber at all.
var scrubber_bypass := 0.0
## Water getting into the loop, in liters per minute.
var leak := 0.0
var water := 0.0
var alarm := 0
var dive_seconds := 0.0
## Carbon dioxide in the inhaled gas, in bar.
var inspired_co2 := 0.0

var _pressure := 1.0
var _solenoid_clock := 0.0
var _vented := 0.0
var _runaway := {"oxygen": 0.0, "diluent": 0.0}
var _manual := {"oxygen": 0.0, "diluent": 0.0}


class Cell:
	## Reading divided by true PO2. Calibration sets it to 1.
	var gain := 1.0
	## An old cell stops rising above this PO2.
	var limit := 9.0
	var _lagged := 0.21

	func follow(po2: float, delta: float) -> void:
		_lagged = lerpf(_lagged, po2, 1.0 - exp(-delta / 5.0))

	func reading() -> float:
		return minf(_lagged, limit) * gain

	## Output in millivolts. A healthy cell gives about 50 in pure oxygen at the surface.
	func millivolts() -> float:
		return minf(_lagged, limit) * (50.0 if limit > 2.0 else 38.0) / 0.98

	func calibrate(po2: float) -> void:
		gain = po2 / maxf(minf(_lagged, limit), 0.05)


func volume() -> float:
	return (loop_oxygen + loop_inert) / _pressure


## True PO2 in the loop, in bar.
func po2() -> float:
	return loop_oxygen / maxf(loop_oxygen + loop_inert, 0.01) * _pressure


## What the electronics believe: the average of the two cells that agree best.
func voted_po2() -> float:
	var r := readings()
	r.sort()
	return (r[0] + r[1]) * 0.5 if r[1] - r[0] < r[2] - r[1] else (r[1] + r[2]) * 0.5


func readings() -> Array[float]:
	var out: Array[float] = []
	for cell in cells:
		out.append(cell.reading())
	return out


func cells_disagree() -> bool:
	var r := readings()
	return r.max() - voted_po2() > 0.2 or voted_po2() - r.min() > 0.2


func setpoint() -> float:
	return HIGH_SETPOINT if (_pressure - 1.0) * 10.0 > SWITCH_DEPTH else LOW_SETPOINT


## Fraction of the scrubber used up. Past 1 it is letting carbon dioxide through.
func scrubber_fraction() -> float:
	return scrubber_used / SCRUBBER_LIFE


## Rated minutes left on the handset's scrubber timer.
func scrubber_minutes() -> float:
	return maxf(1.0 - scrubber_fraction(), 0.0) * 168.0


func loop_breathable() -> bool:
	return volume() > LOOP_EMPTY and water < FLOODED


## PO2 of the gas the diver is inhaling, or -1 when there is nothing to breathe.
func inspired_po2() -> float:
	if on_bailout:
		return bailout.oxygen * _pressure if bailout.delivers() else -1.0
	return po2() if loop_breathable() else -1.0


func turn_valve(cylinder: Cylinder, open: bool) -> void:
	if cylinder.open != open:
		cylinder.open = open
		valve_turned.emit(cylinder.name, open)


func set_bailout(open: bool) -> void:
	if on_bailout != open:
		on_bailout = open
		bailout_changed.emit(open)


## Fills the loop with pure oxygen, for calibrating at the surface.
func flush_with_oxygen() -> void:
	var gas := oxygen.take(LOOP_NORMAL * 3.0 * _pressure)
	if gas > 0.0:
		loop_oxygen = LOOP_NORMAL * _pressure * 0.98
		loop_inert = LOOP_NORMAL * _pressure * 0.02
		gas_added.emit("oxygen", gas, false)


## breathing is liters per minute moved by the lungs. work is 0 to 1.
func step(delta: float, depth: float, burn: float, breathing: float, work: float) -> void:
	_pressure = Buoyancy.pressure(depth)
	if depth > 1.0:
		dive_seconds += delta
	if on_bailout:
		bailout.take(breathing * _pressure * delta / 60.0)
		inspired_co2 = 0.0
	else:
		loop_oxygen = maxf(loop_oxygen - burn * delta / 60.0, 0.0)
		_scrub(delta, burn, work)
		if depth > 0.3:
			water += leak * delta / 60.0
	if powered:
		battery = maxf(battery - delta / 60.0, 0.0)
		powered = battery > 0.0
	_buttons(delta)
	_stuck_valves(delta)
	_solenoid(delta)
	if not on_bailout and volume() < LOOP_LOW:
		_add("diluent", (LOOP_LOW + 0.5 - volume()) * _pressure, true)
	_vent()
	for cell in cells:
		cell.follow(po2(), delta)
	_check_alarm()


func _scrub(delta: float, burn: float, work: float) -> void:
	var produced := burn * 0.9
	scrubber_used += produced * delta / 60.0
	# Deeper and harder breathing push gas through before it is absorbed.
	var haste := (1.0 + 0.45 * (_pressure - 1.0)) * (0.7 + 0.8 * work)
	var spent := smoothstep(0.85, 1.25, scrubber_fraction() * (0.9 + 0.1 * haste))
	var soaked := clampf(water / FLOODED, 0.0, 1.0) * 0.3
	inspired_co2 = clampf((scrubber_bypass + spent + soaked) * haste, 0.0, 1.0) * EXHALED_CO2


func _add(gas: String, liters: float, auto: bool) -> float:
	var cylinder := oxygen if gas == "oxygen" else diluent
	var given := cylinder.take(liters)
	loop_oxygen += given * cylinder.oxygen
	loop_inert += given * (1.0 - cylinder.oxygen)
	if auto and given > 0.0:
		gas_added.emit(gas, given, true)
	return given


func _buttons(delta: float) -> void:
	for gas: String in _manual:
		var held := add_oxygen if gas == "oxygen" else add_diluent
		if held:
			var before: float = _manual[gas]
			_manual[gas] += _add(gas, (OXYGEN_BUTTON if gas == "oxygen" else DILUENT_BUTTON) * delta, false)
			# One event at the first gas, then about every half second.
			var pulse := (OXYGEN_BUTTON if gas == "oxygen" else DILUENT_BUTTON) * 0.5
			if _manual[gas] > 0.0 and (before == 0.0 or floorf(before / pulse) != floorf(_manual[gas] / pulse)):
				gas_added.emit(gas, pulse, false)
		else:
			_manual[gas] = 0.0


func battery_volts() -> float:
	return lerpf(3.2, 3.9, clampf(battery / 300.0, 0.0, 1.0))


## Share of nitrogen in the gas being breathed.
func inspired_nitrogen() -> float:
	return 1.0 - bailout.oxygen if on_bailout else 1.0 - po2() / _pressure


func _stuck_valves(delta: float) -> void:
	if solenoid_stuck == "open":
		_run_away("oxygen", STUCK_OXYGEN * delta)
	if diluent_stuck and not on_bailout:
		_run_away("diluent", STUCK_DILUENT * delta)


## Gas that keeps coming until the cylinder valve is shut.
func _run_away(gas: String, liters: float) -> void:
	_runaway[gas] += _add(gas, liters, false)
	if _runaway[gas] > (0.8 if gas == "oxygen" else 1.8):
		_runaway[gas] = 0.0
		gas_added.emit(gas, 1.0, true)


func _solenoid(delta: float) -> void:
	_solenoid_clock += delta
	if not powered or not automatic or solenoid_stuck != "" or _solenoid_clock < SOLENOID_INTERVAL:
		return
	var gap := setpoint() - voted_po2()
	if gap < 0.015:
		return
	_solenoid_clock = 0.0
	solenoid_fired.emit(_add("oxygen", clampf(gap * volume(), 0.15, 1.6), false))


func _vent() -> void:
	var extra := volume() - LOOP_FULL
	if extra <= 0.0:
		return
	var keep := LOOP_FULL / volume()
	_vented += extra
	loop_oxygen *= keep
	loop_inert *= keep
	if _vented > 0.6:
		loop_vented.emit(_vented)
		_vented = 0.0


func _check_alarm() -> void:
	var level := 0
	if powered:
		var seen := voted_po2()
		if seen < 0.4 or seen > 1.6:
			level = 2
		elif cells_disagree() or minf(oxygen.bar, diluent.bar) < RESERVE_BAR or scrubber_fraction() > 0.9 \
				or absf(seen - setpoint()) > 0.35 and dive_seconds > 90.0:
			level = 1
		elif battery < LOW_BATTERY:
			level = 1
	if level != alarm:
		alarm = level
		alarm_changed.emit(level)
