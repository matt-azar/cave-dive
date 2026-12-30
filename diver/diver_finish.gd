class_name DiverFinish
## The surfaces of the diver's equipment, by the names tools/diver/gear.py gives them.

const SHADER := preload("res://diver/gear.gdshader")
const DETAIL := preload("res://diver/detail.png")

## Roughness, metal, bump strength, and how much of each detail: grain, blotches, weave, scratches.
const FINISHES := {
	"suit": [0.62, 0.0, 0.5, Vector4(0.15, 0.25, 1.0, 0.0)],
	"nylon": [0.78, 0.0, 0.9, Vector4(0.2, 0.2, 1.0, 0.0)],
	"lung": [0.72, 0.0, 0.8, Vector4(0.2, 0.2, 1.0, 0.0)],
	"neoprene": [0.85, 0.0, 0.7, Vector4(1.0, 0.3, 0.0, 0.0)],
	"rubber": [0.58, 0.0, 0.35, Vector4(0.8, 0.4, 0.0, 0.3)],
	"glove": [0.5, 0.0, 0.45, Vector4(0.9, 0.5, 0.0, 0.1)],
	"plastic": [0.42, 0.0, 0.25, Vector4(0.6, 0.2, 0.0, 0.6)],
	"paint": [0.36, 0.0, 0.25, Vector4(0.2, 0.3, 0.0, 1.0)],
	"metal": [0.34, 0.85, 0.25, Vector4(0.3, 0.3, 0.0, 1.0)],
	"alloy": [0.42, 0.8, 0.25, Vector4(0.5, 0.5, 0.0, 1.0)],
	"skin": [0.55, 0.0, 0.3, Vector4(1.0, 0.4, 0.0, 0.0)],
	"wet": [0.08, 0.0, 0.0, Vector4.ZERO],
}


static func all() -> Dictionary:
	var made := {}
	for finish: String in FINISHES:
		var values: Array = FINISHES[finish]
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("detail", DETAIL)
		material.set_shader_parameter("roughness", values[0])
		material.set_shader_parameter("metallic", values[1])
		material.set_shader_parameter("bump", values[2])
		material.set_shader_parameter("mix_of", values[3])
		made[finish] = material
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.02, 0.04, 0.045, 0.34)
	glass.roughness = 0.04
	glass.metallic_specular = 0.8
	made["glass"] = glass
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.8, 0.85, 0.85)
	lamp.roughness = 0.1
	lamp.emission_enabled = true
	lamp.emission = Color(0.82, 0.95, 1.0)
	made["lamp"] = lamp
	return made
