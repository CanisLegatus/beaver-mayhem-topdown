shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap,repeat_enable;
uniform sampler2D mr_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap,repeat_enable;
uniform float strength=.49;
uniform bool vertex_tint=false;
uniform vec3 ml=vec3(.062552,.07285,-.026221);
uniform vec3 ll=vec3(.058756,.07515,-.047996);
uniform vec3 mr=vec3(.062545,.07285,.021913);
uniform vec3 lr=vec3(.058749,.07515,.043688);
varying vec3 local;
uniform bool head_deform=false;
uniform mat4 ear_left_pose;
uniform mat4 ear_right_pose;
uniform mat4 jaw_pose;
void vertex(){
 local=VERTEX;
 if(head_deform){
  float side=smoothstep(.058,.093,abs(local.z))*(1.-smoothstep(.028,.073,local.x))*smoothstep(-.077,-.002,local.y);
  float lower=smoothstep(.049,.105,local.x)*(1.-smoothstep(-.056,-.014,local.y))*(1.-smoothstep(.040,.065,abs(local.z)));
  mat4 ear=local.z<0.?ear_left_pose:ear_right_pose;
  vec3 ears=(ear*vec4(local,1.)).xyz;
  vec3 mouth=(jaw_pose*vec4(local,1.)).xyz;
  VERTEX+=(ears-local)*side+(mouth-local)*lower*.78;
  NORMAL=normalize(NORMAL+(mat3(ear)*NORMAL-NORMAL)*side+(mat3(jaw_pose)*NORMAL-NORMAL)*lower*.78);
 }
}
float pocket(vec3 x,vec3 anchor,vec3 to_eye){
 vec3 d=(x-anchor)*1000.;
 float u=dot(d,to_eye);
 vec3 t=d-u*to_eye;
 float near=1.-smoothstep(.65,3.8,length(vec3(t.x,t.y*1.25,t.z)));
 // Restrict rolloff to the actual small inward-facing canthal pocket.
 return near*smoothstep(-.65,.85,u)*(1.-smoothstep(2.40,5.0,u));
}
void fragment(){
 vec4 al=texture(albedo_map,UV),orm=texture(mr_map,UV);
 float m=max(max(pocket(local,ml,normalize(ll-ml)),pocket(local,ll,normalize(ml-ll))),max(pocket(local,mr,normalize(lr-mr)),pocket(local,lr,normalize(mr-lr))));
 float contact=strength*m;
 ALBEDO=al.rgb*(vertex_tint?COLOR.rgb:vec3(1.))*mix(vec3(1.),vec3(.44,.49,.56),contact);
 ROUGHNESS=orm.g;METALLIC=orm.b;SPECULAR=.32*(1.-contact*.45);
 AO=1.-contact*.15;
 NORMAL_MAP=texture(normal_map,UV).rgb;NORMAL_MAP_DEPTH=.60;
}
