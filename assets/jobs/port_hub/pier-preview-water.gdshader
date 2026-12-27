shader_type spatial;
render_mode cull_disabled;
varying vec3 world_p;
void vertex(){
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float a=.035*sin(w.x*2.7+w.z*3.1-TIME*2.0) + .077*sin(w.z*.53+w.x*.18-TIME*1.1);
 VERTEX.y+=a;
 world_p=w;
}
void fragment(){
 vec2 p=world_p.xz;
 vec3 view_vector=CAMERA_POSITION_WORLD-world_p;
 float distance_m=length(view_vector);
 float d=1.-smoothstep(8.,65.,distance_m);
 vec2 warp=vec2(sin(p.x*.081+p.y*.135-TIME*.10),cos(p.x*.133-p.y*.07+TIME*.23));
 float w1=sin(dot(p,vec2(.71,2.52))+warp.x*1.77-TIME*1.63);
 float w2=sin(dot(p,vec2(2.84,-1.23))+warp.y*2.52+TIME*1.43);
 float w3=sin(dot(p,vec2(1.13,3.54))+warp.x*3.35-TIME*.83);
 float color=(.004*w1+.0025*w2+.003*w3)*d;
 vec3 nn=normalize(vec3(d*(.063*w1+.042*w3),1.,d*(.077*w2+.033*w1)));
 float a=pow(1.-clamp(dot(nn,normalize(view_vector)),0.,1.),2.);
 ALBEDO=mix(vec3(.015,.102,.127)+color,vec3(.152,.239,.284),a);
 ROUGHNESS=.29;METALLIC=.11;
}
