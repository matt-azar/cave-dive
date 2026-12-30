shader_type canvas_item;
// Narrowing sight, then darkness.

uniform float tunnel = 0.0;
uniform float dark = 0.0;

void fragment() {
	float d = distance(UV, vec2(0.5)) * 1.4;
	float edge = smoothstep(mix(1.15, 0.12, tunnel), mix(1.7, 0.75, tunnel), d);
	COLOR = vec4(0.0, 0.0, 0.0, max(edge * min(tunnel * 3.0, 1.0), dark));
}
