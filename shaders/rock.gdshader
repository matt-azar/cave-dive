shader_type spatial;
// Gray rock with a pale silt layer on surfaces that face up.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 rock_color : source_color = vec3(0.43, 0.43, 0.42);
uniform vec3 silt_color : source_color = vec3(0.60, 0.57, 0.50);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float triplanar(vec3 p, vec3 w) {
	return texture(grain, p.zy).r * w.x + texture(grain, p.xz).r * w.y + texture(grain, p.xy).r * w.z;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float coarse = triplanar(world_pos * 0.13, w);
	float fine = triplanar(world_pos * 0.7, w);
	float height = coarse * 0.6 + fine * 0.4;

	// Bump the normal using screen-space derivatives of the height.
	vec3 dx = dFdx(world_pos);
	vec3 dy = dFdy(world_pos);
	vec3 rx = cross(dy, n);
	vec3 ry = cross(n, dx);
	float det = dot(dx, rx);
	vec3 slope = sign(det) * (dFdx(height) * rx + dFdy(height) * ry);
	vec3 bumped = normalize(max(abs(det), 1e-6) * n - 0.22 * slope);

	float silt = smoothstep(0.55, 0.85, n.y + (fine - 0.5) * 0.3);
	ALBEDO = mix(rock_color * mix(0.45, 1.25, height), silt_color * mix(0.85, 1.1, fine), silt);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(bumped, n, silt * 0.7), 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
