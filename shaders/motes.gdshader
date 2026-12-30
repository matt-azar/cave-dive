shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Particles suspended in the water. They wrap around the camera and only show in the beam.

uniform vec3 light_pos;
uniform vec3 light_dir;
uniform vec3 drift;
uniform float light_on = 1.0;
// Light lost per meter to silt around the camera.
uniform float silt = 0.0;
uniform float box_size = 5.0;

varying float glow;

void vertex() {
	vec3 center = mod(INSTANCE_CUSTOM.xyz * box_size + drift + vec3(0.02, -0.012, 0.015) * TIME - CAMERA_POSITION_WORLD, box_size)
			- box_size * 0.5 + CAMERA_POSITION_WORLD;
	float size = mix(0.002, 0.006, INSTANCE_CUSTOM.w);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * size;

	vec3 to_mote = center - light_pos;
	float d = length(to_mote);
	float cone = dot(to_mote / max(d, 0.001), light_dir);
	float beam = smoothstep(0.978, 0.992, cone) + 0.12 * smoothstep(0.7, 0.95, cone);
	float edge = 1.0 - smoothstep(box_size * 0.35, box_size * 0.5, distance(center, CAMERA_POSITION_WORLD));
	glow = light_on * beam * edge * smoothstep(0.25, 0.7, d) / (0.6 + d * 0.5);
	glow *= (1.0 + min(silt, 3.0)) * exp(-silt * distance(center, CAMERA_POSITION_WORLD));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float disc = smoothstep(0.5, 0.1, distance(UV, vec2(0.5)));
	ALBEDO = vec3(0.75, 0.85, 0.85) * glow * disc * 1.6;
}
