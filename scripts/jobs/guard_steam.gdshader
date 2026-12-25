shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float drift_time = 0.0;
uniform float variation = 0.0;

float hash(vec2 p) {
 return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
 vec2 b = floor(p);
 vec2 f = fract(p);
 f = f*f*(3.0-2.0*f);
 return mix(mix(hash(b),hash(b+vec2(1,0)),f.x),mix(hash(b+vec2(0,1)),hash(b+vec2(1)),f.x),f.y);
}
void fragment() {
 vec2 q = UV - 0.5;
 float wave = 0.14*sin(UV.y*5.2+drift_time*1.35+variation);
 float soft = 1.0-smoothstep(0.08,0.43,length(vec2((q.x-wave)*1.24,q.y)));
 float filaments = noise(UV*vec2(5.3,4.0)+vec2(variation,drift_time*0.49));
 filaments = smoothstep(0.09,0.88,filaments) * (0.50+0.50*noise(UV*vec2(10.3,6.0)+vec2(-variation,drift_time*0.8)));
 ALBEDO = vec3(0.87,0.89,0.83);
 ALPHA = opacity * soft * filaments;
}
