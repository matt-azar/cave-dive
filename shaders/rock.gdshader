shader_type spatial;
// Florida limestone: pale, scalloped by flow, stained dark by iron minerals, with silt on
// surfaces that face up. Light loses red with distance, as it does in water.

uniform sampler2D limestone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D silt : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 pale : source_color = vec3(0.80, 0.74, 0.60);
uniform vec3 ochre : source_color = vec3(0.62, 0.43, 0.23);
uniform vec3 stain : source_color = vec3(0.13, 0.10, 0.085);
uniform vec3 sand : source_color = vec3(0.66, 0.60, 0.47);
uniform vec3 absorb = vec3(0.045, 0.010, 0.009);

varying vec3 world_pos;
varying vec3 world_normal;
varying float eye_distance;
// Large color patches change slowly, so they are worked out per vertex to save texture reads.
varying float iron_patch;
varying float warm_patch;
varying float caustic;

#include "river.gdshaderinc"

vec3 blend(vec3 n) {
	vec3 w = pow(abs(n), vec3(5.0));
	return w / (w.x + w.y + w.z);
}

float height_at(vec3 p, vec3 w) {
	return textureLod(silt, p.zy, 2.0).b * w.x + textureLod(silt, p.xz, 2.0).b * w.y + textureLod(silt, p.xy, 2.0).b * w.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 w = blend(world_normal);
	iron_patch = height_at(world_pos * 0.055, w);
	warm_patch = height_at(world_pos * 0.021 + 0.5, w);
}

// Triplanar normal and height. Returns the tangent offset in world space, and height in w.
vec4 triplanar(sampler2D tex, vec3 p, vec3 w) {
	vec3 x = texture(tex, p.zy).rgb;
	vec3 y = texture(tex, p.xz).rgb;
	vec3 z = texture(tex, p.xy).rgb;
	vec2 nx = x.rg * 2.0 - 1.0;
	vec2 ny = y.rg * 2.0 - 1.0;
	vec2 nz = z.rg * 2.0 - 1.0;
	vec3 offset = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;
	return vec4(offset, x.b * w.x + y.b * w.y + z.b * w.z);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = blend(n);
	vec4 big = triplanar(limestone, world_pos * 0.42, w);
	vec4 small = triplanar(limestone, world_pos.zxy * 1.9 + 0.37, w.zxy);
	// Silt only lies on floors, so one projection from above is enough.
	vec3 grit = texture(silt, world_pos.xz * 0.9).rgb;

	float cavity = mix(0.55, 1.08, smoothstep(0.05, 0.6, big.w)) * mix(0.8, 1.08, small.w);
	float iron = smoothstep(0.50, 0.66, iron_patch + (big.w - 0.4) * 0.25 - n.y * 0.05);
	float warm = smoothstep(0.42, 0.66, warm_patch + small.w * 0.1);
	vec3 rock = mix(pale, ochre, warm * 0.6);
	rock = mix(rock, stain, iron * 0.82) * cavity;

	float covered = smoothstep(0.50, 0.80, n.y + (grit.b - 0.5) * 0.35 - (big.w - 0.4) * 0.2);
	ALBEDO = mix(rock, sand * mix(0.82, 1.06, grit.b), covered);
	vec3 bump = mix(big.xyz * 0.65 + small.yzx * 0.3, vec3(grit.r - 0.5, 0.0, grit.g - 0.5) * 0.3, covered);
	ALBEDO *= river_tint(world_pos);
	caustic = 1.0;
	if (world_pos.y > -9.0) {
		// Ripples focus sunlight into a moving web of bright lines on the shallow floor.
		float a = texture(limestone, world_pos.xz * 0.21 + TIME * vec2(0.011, 0.006)).b;
		float b = texture(limestone, world_pos.zx * 0.17 - TIME * vec2(0.008, 0.012)).b;
		float web = smoothstep(0.30, 0.62, min(a, b));
		caustic = mix(1.0, 0.72 + 2.6 * web, exp(world_pos.y * 0.22) * (1.0 - 0.7 * river_side(world_pos.xz)));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump), 0.0)).xyz);
	ROUGHNESS = mix(0.82, 0.97, covered);
	SPECULAR = 0.2;
	eye_distance = length(VERTEX);
}

void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	vec3 path = exp(-absorb * eye_distance * 2.0);
	if (LIGHT_IS_DIRECTIONAL) {
		// Sunlight fades and turns blue on the way down.
		path *= exp(vec3(0.16, 0.075, 0.065) * min(world_pos.y, 0.0)) * caustic;
	}
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR * path / PI;
}
