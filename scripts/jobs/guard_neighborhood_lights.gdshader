shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float time_minutes = 0.0;
uniform float night_visibility = 0.0;
uniform bool near_glass = false;
uniform vec3 glass_color : source_color = vec3(.23,.25,.27);
varying flat vec4 program;

void vertex() {
 program = near_glass ? INSTANCE_CUSTOM : COLOR;
}

void fragment() {
 float on_min = 66.0 + 92.0 * program.r;
 // Closing spread is intentionally front-loaded: by 01:00 most residents sleep.
 float off_min = 173.0 + 273.0 * program.g * program.g;
 float wake_min = 335.0 + 145.0 * program.b;
 float lights = smoothstep(on_min, on_min + 4.0, time_minutes)
  * (1.0 - smoothstep(off_min, off_min + 3.0, time_minutes));
 float waking = step(.972, program.a) * smoothstep(wake_min, wake_min+2.0,time_minutes)
  * (1.0 - smoothstep(wake_min+11.0,wake_min+14.0,time_minutes));
 lights = max(lights, waking) * night_visibility;
 if (near_glass && lights < .002) { discard; }
 float curtain = near_glass ? mix(.66,1.0,smoothstep(.03,.63,UV.x)) * mix(.65,1.0,1.0-UV.y) : .90;
 vec3 tint = mix(vec3(1.,.51,.19),vec3(.86,.82,.59), program.b);
 // Cool dielectric daylight sheen. No daytime amber self-illumination.
 float fresnel=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),4.0);
 ROUGHNESS = .34;
 SPECULAR = .64;
 ALBEDO = mix(glass_color,vec3(.33,.42,.49),fresnel*.42);
 EMISSION = tint * lights * (.74 + program.a*.44) * curtain;
}
