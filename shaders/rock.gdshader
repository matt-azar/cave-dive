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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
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
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 big = triplanar(limestone, world_pos * 0.42, w);
	vec4 small = triplanar(limestone, world_pos.zxy * 1.9 + 0.37, w.zxy);
	vec4 patches = triplanar(silt, world_pos * 0.055, w);
	vec4 patches2 = triplanar(silt, world_pos * 0.021 + 0.5, w);
	vec4 grit = triplanar(silt, world_pos * 0.9, w);

	float cavity = mix(0.55, 1.08, smoothstep(0.05, 0.6, big.w)) * mix(0.8, 1.08, small.w);
	float iron = smoothstep(0.50, 0.66, patches.w + (big.w - 0.4) * 0.25 - n.y * 0.05);
	float warm = smoothstep(0.42, 0.66, patches2.w + small.w * 0.1);
	vec3 rock = mix(pale, ochre, warm * 0.6);
	rock = mix(rock, stain, iron * 0.82) * cavity;

	float covered = smoothstep(0.50, 0.80, n.y + (grit.w - 0.5) * 0.35 - (big.w - 0.4) * 0.2);
	ALBEDO = mix(rock, sand * mix(0.82, 1.06, grit.w), covered);
	vec3 bump = mix(big.xyz * 0.65 + small.yzx * 0.3, grit.xyz * 0.5, covered);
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
		path *= exp(vec3(0.16, 0.075, 0.065) * min(world_pos.y, 0.0));
	}
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR * path / PI;
}
