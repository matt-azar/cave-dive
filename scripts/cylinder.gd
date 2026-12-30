class_name Cylinder
extends RefCounted
## One gas cylinder with its valve. Gas is counted in liters at surface pressure.

const PSI_PER_BAR := 14.504
## A regulator stops delivering near this pressure.
const EMPTY_BAR := 8.0

var name := ""
## What the tape on the cylinder says is inside.
var label := ""
## Oxygen fraction actually inside.
var oxygen := 0.21
## Water volume in liters.
var size := 3.0
var bar := 200.0
var open := true


func _init(title := "", tape := "", fraction := 0.21, liters := 3.0, pressure := 200.0) -> void:
	name = title
	label = tape
	oxygen = fraction
	size = liters
	bar = pressure


func psi() -> float:
	return bar * PSI_PER_BAR


func delivers() -> bool:
	return open and bar > EMPTY_BAR


## Takes gas out and returns how much actually came, which is 0 with the valve shut.
func take(liters: float) -> float:
	if not delivers():
		return 0.0
	var given := minf(liters, (bar - EMPTY_BAR) * size)
	bar -= given / size
	return given
