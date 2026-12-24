shader_type spatial;
render_mode cull_disabled;
uniform sampler2D citizen_atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 tile;
varying float impact;
void vertex() {
 impact=INSTANCE_CUSTOM.z;
 tile=round(INSTANCE_CUSTOM.xy*vec2(3.0,2.0));
 vec3 y=normalize(MODEL_MATRIX[1].xyz);
 vec3 to_camera=INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz;
 vec3 x=normalize(cross(y,to_camera+vec3(0.,0.,.00001)));
 vec3 z=normalize(cross(x,y));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(x*length(MODEL_MATRIX[0].xyz),0.),
    vec4(y*length(MODEL_MATRIX[1].xyz),0.),
    vec4(z*length(MODEL_MATRIX[2].xyz),0.), MODEL_MATRIX[3]);
 MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment(){
 vec4 paint=texture(citizen_atlas,(tile+(vec2(2.)+UV*252.)/256.)/vec2(4.,3.));
 ALBEDO=mix(paint.rgb,vec3(1.,.51,.23),impact*.64); ALPHA=paint.a; ALPHA_SCISSOR_THRESHOLD=.43; ROUGHNESS=1.;
}
