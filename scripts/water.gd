class_name CaveWater
extends Node3D
## Surface, sunlight and water color. Daylight fades with distance from the two springs.

var view: DiverView
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var _surface := MeshInstance3D.new()


func _init(target: DiverView) -> void:
	view = target


func _ready() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.75, 0.85)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.25, 0.6, 0.65)
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.25
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	# Makes the beam itself visible. Only the Forward+ renderer supports it.
	environment.volumetric_fog_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	environment.volumetric_fog_density = 0.007
	environment.volumetric_fog_albedo = Color(0.12, 0.176, 0.19)
	environment.volumetric_fog_length = 28.0
	environment.volumetric_fog_ambient_inject = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	sun.rotation = Vector3(-1.25, 0.5, 0.0)
	sun.light_energy = 0.6
	sun.light_color = Color(0.95, 1.0, 0.92)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.light_volumetric_fog_energy = 24.0
	add_child(sun)

	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/surface.gdshader")
	plane.material = material
	_surface.mesh = plane
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.position = Vector3(-9, 0, 0)
	add_child(_surface)


func daylight_at(at: Vector3) -> float:
	var nearest := minf(at.distance_to(CaveLayout.EAR), at.distance_to(CaveLayout.EYE))
	return pow(clampf(1.0 - nearest / 26.0, 0.0, 1.0), 1.6)


func _process(_delta: float) -> void:
	var day := daylight_at(view.camera.global_position)
	# Out of reach of daylight, the sun and its shadows would only cost heat.
	sun.visible = day > 0.0
	_surface.visible = day > 0.0
	environment.ambient_light_energy = 0.012 + day * 0.35
	environment.fog_light_color = Color(0.003, 0.012, 0.016).lerp(Color(0.09, 0.34, 0.40), day)
	environment.fog_density = lerpf(0.026, 0.035, day)
