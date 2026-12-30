shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// The boundary between river and spring water. Sunlight through it looks like stained glass.

uniform sampler2D swirl : repeat_enable, filter_linear_mipmap;

varying vec3 world_pos;

#include "river.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 drift = world_pos.xz * 0.07 + TIME * vec2(0.010, 0.004);
	float a = textureLod(swirl, drift, 3.0).b;
	float b = textureLod(swirl, drift.yx * 1.9 + a * 0.35 - TIME * 0.006, 3.0).b;
	float thick = smoothstep(0.30, 0.68, a * 0.55 + b * 0.45);
	vec3 thin_color = vec3(0.95, 0.72, 0.20);
	vec3 thick_color = vec3(0.50, 0.10, 0.02);
	ALBEDO = mix(thin_color, thick_color, thick) * 0.55;
	ALPHA = river_side(world_pos.xz) * mix(0.22, 0.86, thick);
}
