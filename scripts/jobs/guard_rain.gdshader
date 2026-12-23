shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float watch_seconds;
uniform float rain_amount;
varying float id_seed;
varying float height_fade;
void vertex() {
 float id = float(INSTANCE_ID);
 id_seed=fract(sin(id*0.672+0.151)*419.71);
 float y = mod(MODEL_MATRIX[3].y - watch_seconds*mix(7.,10.5,id_seed),5.4) + .09;
 VERTEX.y += y - MODEL_MATRIX[3].y;
 VERTEX.x += (5.4-y)*.09;
 height_fade=smoothstep(.09,.54,y)*(1.-smoothstep(4.65,5.5,y));
}
void fragment() {
 float tail=smoothstep(0.,.13,UV.y)*(1.-smoothstep(.50,1.,UV.y));
 ALBEDO=mix(vec3(.44,.55,.69),vec3(.65,.73,.77),id_seed);
 ALPHA=height_fade*tail*mix(.18,.56,id_seed)*rain_amount*step(id_seed,mix(.37,1.,rain_amount));
}
