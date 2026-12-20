shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert;
varying vec3 obj_p;
uniform float side=1.;
void vertex(){obj_p=VERTEX*1000.;}
void fragment(){
 vec3 axis=normalize(vec3(.95,0.,.312*side));
 float polar=acos(clamp(dot(normalize(obj_p),axis),-1.,1.));
 float t=smoothstep(.57,1.08,polar);
 // Pale warm grey organic sclera, not painted white: scene light determines its apparent color.
 ALBEDO=mix(vec3(.53,.515,.485),vec3(.66,.643,.605),t);
 ROUGHNESS=.72;
}
void light(){
 float nl=max(dot(NORMAL,LIGHT),0.);
 DIFFUSE_LIGHT+=ALBEDO*(.36+.64*nl)*LIGHT_COLOR*ATTENUATION/PI;
}
