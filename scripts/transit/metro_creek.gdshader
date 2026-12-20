shader_type spatial;
render_mode cull_disabled;
varying vec3 world_p;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_p.xz;
	float eddies = sin(17.0 * p.x + 5.2 * p.y - 5.3 * TIME);
	float chop = sin(11.8 * p.y - 8.5 * TIME + 1.3 * eddies);
	float glint = pow(max(0.0, chop * .5 + eddies * .31 + .19), 4.0);
	ALBEDO = mix(vec3(.045, .12, .096), vec3(.16, .45, .35), chop * .23 + .36);
	ROUGHNESS = .25 + .22 * (1.0 - glint);
	SPECULAR = .54;
	EMISSION = vec3(.13, .27, .20) * glint * .30;
}
