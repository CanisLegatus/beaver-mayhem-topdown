shader_type spatial;
render_mode depth_draw_opaque,cull_back;
uniform sampler2D finish: source_color,filter_linear_mipmap,repeat_enable;
uniform vec4 tint:source_color=vec4(1.);
uniform float metalness=0.;
uniform float rough=.7;
uniform float texture_scale=4.;
varying vec3 local_position;
varying vec3 local_normal;
void vertex(){
 local_position=VERTEX;
 local_normal=NORMAL;
 POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 // Reverse-Z near-depth band, preserving actual self-depth and normals.
 POSITION.z=mix(POSITION.z,POSITION.w,.94);
}
void fragment(){
 vec3 n=pow(abs(normalize(local_normal)),vec3(3.));
 n/=max(n.x+n.y+n.z,.001);
 vec3 p=local_position*texture_scale;
 vec3 tx=texture(finish,p.yz).rgb*n.x+texture(finish,p.xz).rgb*n.y+texture(finish,p.xy).rgb*n.z;
 ALBEDO=tint.rgb*tx;
 METALLIC=metalness;
 ROUGHNESS=rough;
 EMISSION=ALBEDO*.07;
}
