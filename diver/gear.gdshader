shader_type spatial;
// Cloth, rubber, plastic and metal of the diver. The detail is laid by where each point rests, so it stays put
// when the body bends. tools/diver/build.py packs that place into UV and UV2.x, the wear into UV2.y, and the
// shade of nearby parts into the alpha of COLOR.

uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float bump = 0.5;
uniform vec4 mix_of = vec4(1.0, 0.0, 0.0, 0.0);
uniform float swell = 0.0;
uniform vec3 silt : source_color = vec3(0.42, 0.36, 0.27);

varying vec3 rest;
varying float wear;

void vertex() {
	rest = (vec3(UV, UV2.x) - 0.5) * 4.0;
	wear = UV2.y;
	VERTEX += NORMAL * swell;
}

vec4 laid(vec3 p, vec3 w) {
	return texture(detail, p.zy) * w.x + texture(detail, p.xz) * w.y + texture(detail, p.xy) * w.z;
}

void fragment() {
	vec3 across = dFdx(rest);
	vec3 down = dFdy(rest);
	vec3 side = pow(abs(normalize(cross(across, down) + 1e-12)), vec3(4.0));
	side /= side.x + side.y + side.z;
	vec4 near = laid(rest * 3.5, side);
	vec4 wide = laid(rest * 1.7, side);

	// Detail fades out before it is too small to draw.
	float size = max(length(across), length(down));
	float sharp = 1.0 - smoothstep(0.0006, 0.0025, size);
	float height = dot(vec4(near.r, wide.g, near.b, -near.a), mix_of) * bump * 0.0006;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - slope * sharp);

	float scuff = smoothstep(0.35, 0.9, near.a * 0.8 + wide.a * 0.6) * mix_of.w * wear;
	float dirt = smoothstep(0.45, 0.85, wide.g) * wear * 0.22;
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	tint = mix(tint, tint * 0.6 + 0.12, scuff * (1.0 - metallic));
	tint *= mix(1.0, 0.72 + 0.56 * near.r, 0.5);
	tint = mix(tint, silt * 0.35, dirt);
	ALBEDO = tint * mix(0.45, 1.0, COLOR.a);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.55;
	METALLIC = metallic * (1.0 - dirt);
	ROUGHNESS = clamp(roughness + (wide.g - 0.5) * 0.25 + scuff * 0.2 + dirt * 0.8, 0.04, 1.0);
	SPECULAR = 0.4;
}
