class_name Instruments
extends HBoxContainer
## The handset and the three cylinder gauges, side by side. Used at the surface and underwater.

var diver: Diver
var _gauges: Array[Gauge] = []


func _init(target: Diver) -> void:
	diver = target
	add_theme_constant_override("separation", 14)
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_child(Handset.new(diver))
	for label in ["O2", "DIL", "BAIL"]:
		var gauge := Gauge.new(label, 128.0)
		gauge.red_below = 1000.0
		gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(gauge)
		_gauges.append(gauge)


## A gauge sits on the regulator, so with the valve shut and the hose never charged it reads zero.
func _process(_delta: float) -> void:
	var gas := diver.rebreather
	var tanks: Array[Cylinder] = [gas.oxygen, gas.diluent, gas.bailout]
	for i in 3:
		_gauges[i].value = tanks[i].psi() if tanks[i].open else 0.0
