shader_type fog;
// One silt cloud. The noise is in world space, so overlapping clouds read as one billow.

uniform sampler3D noise : repeat_enable, filter_linear;
uniform vec3 color : source_color = vec3(0.62, 0.55, 0.42);
// Light lost per meter at the center.
uniform float density = 1.0;
uniform vec3 drift = vec3(0.0);

void fog() {
	vec3 from_center = (WORLD_POSITION - OBJECT_POSITION) / (SIZE * 0.5);
	float inside = 1.0 - dot(from_center, from_center);
	vec3 p = WORLD_POSITION - drift;
	float n = texture(noise, p * 0.33).r * 0.65 + texture(noise, p * 0.9 + 0.3).r * 0.35;
	// Noise eats into the thin edge and leaves the core solid.
	float body = smoothstep(0.0, 0.6, inside - n * 1.15 + 0.25) * mix(0.35, 1.3, n);
	// The engine clamps density x albedo in dense fog, which turns it gray. A dark albedo under
	// bright fog lights avoids that. See light_volumetric_fog_energy in diver_view.gd.
	DENSITY = min(density, 4.0) * body;
	ALBEDO = color * 0.2 * mix(0.75, 1.1, n);
}
