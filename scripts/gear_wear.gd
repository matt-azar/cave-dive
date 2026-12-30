class_name GearWear
extends Node
## Failures that begin during a dive. None is random bad luck: each comes from something the
## diver did or a sign seen at the surface, and each gives a warning. The only chance involved
## is how much abuse a part takes today.
##
## A valve rolled shut on rock is modeled on the 2021 Devil's system case in
## docs/references/accidents.md.

## Speed lost in a knock, in m/s, that can harm gear.
const HARD_KNOCK := 0.3
## Rock pressure and scraping above this wears the gear.
const HARD_SCRAPE := 12.0

var diver: Diver
var silt: Silt
var primary: DiveLight
## [seconds, what failed, what caused it, what the diver could have noticed]
var failures: Array = []

## How much each part takes before it fails: meters, knocks, or seconds. One careful trip
## through the White Room squeeze costs the valve 0.9 and the hose 3.7.
var valve_limit := randf_range(1.2, 3.5)
var hose_limit := randf_range(8.0, 16.0)
var light_limit := randf_range(1.4, 2.6)
var silt_limit := randf_range(70.0, 150.0)
var solenoid_limit := randf_range(420.0, 900.0)

var valve_wear := 0.0
var hose_wear := 0.0
var light_wear := 0.0
var silt_wear := 0.0

var _last_bump := 0.0
var _failed := {}


func _init(target: Diver, clouds: Silt, light: DiveLight) -> void:
	diver = target
	silt = clouds
	primary = light


func _fail(id: String, what: String, cause: String, sign_seen: String) -> void:
	_failed[id] = true
	failures.append([diver.rebreather.dive_seconds, what, cause, sign_seen])


func has_failed(id: String) -> bool:
	return _failed.has(id)


func _physics_process(delta: float) -> void:
	if not diver.body.conscious:
		return
	var gas := diver.rebreather
	_scrape(delta, gas)
	_knock()
	_grit(delta, gas)
	if gas.solenoid_worn and gas.dive_seconds > solenoid_limit and not has_failed("solenoid") and gas.powered:
		gas.solenoid_stuck = "shut" if randf() < 0.5 else "open"
		_fail("solenoid", "The oxygen solenoid stuck %s" % gas.solenoid_stuck,
			"The solenoid was already sticking at the surface.",
			"At the surface it fired with a dull, late click. Underwater, PO2 drifted away from the setpoint.")
	if gas.battery <= 0.0 and not has_failed("battery"):
		_fail("battery", "The battery died and the electronics shut off", "The battery was weak before the dive.",
			"It read 3.2 V at the surface, and the handset warned of a low battery.")


## The oxygen valve sits on the back. Rock overhead can roll it shut, a little at a time.
func _scrape(delta: float, gas: Rebreather) -> void:
	var rubbing := diver.contact.load > HARD_SCRAPE and diver.contact.squeeze > 0.12
	if not rubbing:
		return
	var meters := diver.linear_velocity.length() * delta * clampf(diver.contact.squeeze * 2.0, 0.3, 1.5)
	hose_wear += meters
	if diver.contact.side.normalized().dot(diver.global_basis.y) > 0.35:
		valve_wear += meters
	if valve_wear > valve_limit and gas.oxygen.open:
		valve_wear = 0.0
		_fail("valve", "The oxygen valve rolled shut", "The back of the unit scraped along the ceiling in a tight spot.",
			"The valve squeaked as it turned. After that PO2 fell, and the oxygen gauge dropped to zero.")
		gas.turn_valve(gas.oxygen, false)
	if hose_wear > hose_limit and not has_failed("hose"):
		gas.leak += 0.22
		_fail("hose", "A loop hose worked loose and let water in", "The unit was dragged hard along rock.",
			"The scraping and knocking came first, then heavier breathing and lost lift.")


func _knock() -> void:
	var hit := diver.bump if diver.bump > _last_bump + 0.02 else 0.0
	_last_bump = diver.bump
	if hit < HARD_KNOCK:
		return
	hose_wear += hit * 3.0
	if not primary.on or primary.minutes <= 0.0:
		return
	light_wear += hit
	primary.flicker(1.5)
	if light_wear > light_limit:
		primary.minutes = 0.0
		_fail("light", "The primary light went out", "It was knocked against rock at speed.", "It flickered after each earlier knock.")


## Silt gets into the automatic diluent valve while the diver stays in the thick of it.
func _grit(delta: float, gas: Rebreather) -> void:
	if silt.at_face > DiveLog.SILTED_OUT:
		silt_wear += delta
	if silt_wear > silt_limit and not has_failed("diluent"):
		gas.diluent_stuck = true
		_fail("diluent", "The automatic diluent valve stuck open", "It took in grit during minutes in thick silt.",
			"Gas hissed into the loop without stopping, bubbles poured out, and you began to rise.")
