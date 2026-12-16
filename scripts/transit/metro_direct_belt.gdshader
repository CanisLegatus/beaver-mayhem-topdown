shader_type spatial;
render_mode diffuse_burley;

uniform float direction = 1.0;
varying vec3 world_point;
varying float centre_offset;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre_offset = VERTEX.x * 2.14;
}

void fragment() {
	float across = abs(centre_offset);
	float comb = 1.0 - smoothstep(0.13, 0.21, fract(world_point.z * 6.25 - TIME * 13.75 * direction));
	float rail_mark = 1.0 - smoothstep(0.038, 0.058, abs(across - 0.89));
	float rib = step(0.65, fract(centre_offset * 26.0));
	ALBEDO = mix(vec3(0.25, 0.29, 0.28) - comb * 0.07 - rib * 0.028, vec3(0.73, 0.52, 0.20), rail_mark);
	METALLIC = 0.38;
	ROUGHNESS = 0.52;
}
