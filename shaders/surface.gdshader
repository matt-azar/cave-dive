shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The water surface seen from below: sky inside Snell's window, dark reflection outside it.


varying vec3 world_pos;

#include "river.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Small crossing waves, flattened with distance so they do not shimmer.
	vec2 slope = vec2(0.0);
	float amount = 0.075 * exp(-0.12 * distance(world_pos, CAMERA_POSITION_WORLD));
	float angle = 0.4;
	float frequency = 1.7;
	for (int i = 0; i < 6; i++) {
		vec2 along = vec2(cos(angle), sin(angle));
		slope += along * cos(dot(world_pos.xz, along) * frequency + TIME * sqrt(9.8 * frequency) * 0.5) * amount;
		angle += 2.2;
		frequency *= 1.45;
	}
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 view = normalize(world_pos - CAMERA_POSITION_WORLD);
	float up = abs(dot(view, n));
	// Total internal reflection starts 48.6 degrees from vertical.
	float window = smoothstep(0.62, 0.74, up);
	vec3 sky = mix(vec3(0.45, 0.72, 0.66), vec3(0.85, 0.98, 1.0), smoothstep(0.7, 1.0, up));
	float near = exp(-0.05 * distance(world_pos, CAMERA_POSITION_WORLD));
	// Outside the window the surface mirrors the bright sand, broken up by the waves.
	float glint = clamp(0.9 + (slope.x + slope.y) * 3.2, 0.5, 1.6);
	ALBEDO = mix(vec3(0.12, 0.34, 0.33) * glint, sky * 1.3, window) * mix(0.35, 1.0, near);
	float light = dot(ALBEDO, vec3(0.33));
	ALBEDO = mix(ALBEDO, light * vec3(1.35, 0.68, 0.20), river_side(world_pos.xz) * 0.9);
}
