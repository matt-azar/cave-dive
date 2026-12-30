// Where the tea-colored river water lies. Keep in step with scripts/water.gd.

float river_side(vec2 at) {
	return smoothstep(-7.0, -2.5, at.x);
}

vec3 river_tint(vec3 at) {
	float inside = river_side(at.xz) * smoothstep(-1.95, -1.45, at.y);
	return mix(vec3(1.0), vec3(0.92, 0.50, 0.17), inside);
}
