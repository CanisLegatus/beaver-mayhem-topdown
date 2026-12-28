shader_type spatial;
render_mode blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
uniform float flash;
uniform bool broad_wetness=false;
uniform float lamp_power=0.;
varying float patch_id;
varying vec3 world_pos;
void vertex(){patch_id=float(INSTANCE_ID);world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
// Mobile approximation of specular reflection of the real, fixed practicals.
// No painted light blob: response depends on view ray, source distance and
// angle, and source power. Blackout explicitly zeros the reflected radiance.
float lamp_reflect(vec3 p,vec3 eye,vec3 source,float strength) {
 vec3 v=normalize(eye-p);
 vec3 r=reflect(-v,vec3(0.,1.,0.));
 vec3 delta=source-p;
 float d2=max(dot(delta,delta),.25);
 float angle=max(dot(r,normalize(delta)),0.);
 float lobe=pow(angle,22.)*.64+pow(angle,85.)*.36;
 return lobe*strength/(1.+d2*.09);
}
void fragment(){
 vec2 p=2.*(UV-vec2(.5));float theta=atan(p.y,p.x);
 float shore=length(p)+.10*sin(6.*theta+patch_id)+.067*cos(9.*theta-patch_id);
 float flood=mix(.32,1.,sqrt(clamp(wetness,0.,1.)));
 float edge=1.-smoothstep(.72,.96,shore/flood);
 float ripple=sin(21.*length((p-vec2(.12,-.14))*vec2(.8,1.5))-watch_seconds*15.+patch_id);
 // Underlying actual pavement stays readable; no opaque ink patches.
 ALBEDO=mix(vec3(.24,.25,.25),vec3(.30,.32,.34),rain_amount*.30);
 ROUGHNESS=clamp(.15+.12*rain_amount+.025*ripple*rain_amount,.10,.38);
 METALLIC=.02;SPECULAR=.72;
 float g=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(2.36,3.35,-9.55),.94);
 g+=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(5.18,2.31,-18.43),.60);
 g+=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(-7.21,3.70,-19.58),.68);
 g+=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(7.21,3.70,-19.58),.68);
 g+=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(-6.37,2.41,.135),.65);
 g+=lamp_reflect(world_pos,CAMERA_POSITION_WORLD,vec3(6.37,2.41,-1.005),.65);
 EMISSION=vec3(1.,.64,.35)*g*lamp_power*wetness*(.8+.2*ripple*rain_amount);
 ALPHA=edge*wetness*(.24+.36*clamp(g*lamp_power,0.,1.));
 NORMAL_MAP=vec3(.5+.045*ripple*rain_amount,.5+.025*cos(ripple*3.)*rain_amount,1.);
 NORMAL_MAP_DEPTH=.25;
}
