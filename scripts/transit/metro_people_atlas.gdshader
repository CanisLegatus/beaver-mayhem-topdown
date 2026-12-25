shader_type spatial;
render_mode cull_disabled;
uniform sampler2D citizen_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 atlas_grid=vec2(24.,7.);
varying vec2 tile;
varying float impact;
varying float mir;
void vertex() {
 impact=INSTANCE_CUSTOM.z;
 float start=round(INSTANCE_CUSTOM.x*1024.0);
 float theta=round(INSTANCE_CUSTOM.y*7.0)*6.28318530718/8.0;
 vec3 local_heading=vec3(sin(theta),0.,cos(theta));
 vec3 world_heading=mat3(MODEL_MATRIX)*local_heading;
 vec3 to_camera=INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz;
 vec2 eye=normalize(to_camera.xz+vec2(.000001,0.));
 vec2 h=normalize(world_heading.xz);
 float a=-atan(eye.x*h.y-eye.y*h.x,dot(eye,h));
 float dir=mod(round(a*8./6.28318530718)+8.,8.);
 float index=start+min(dir,8.-dir);
 tile=vec2(mod(index,atlas_grid.x),floor(index/atlas_grid.x));
 mir=step(4.5,dir);
 vec3 y=normalize(MODEL_MATRIX[1].xyz);
 vec3 x=normalize(cross(y,to_camera+vec3(0.,0.,.00001)));
 vec3 z=normalize(cross(x,y));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(x*length(MODEL_MATRIX[0].xyz),0.),
    vec4(y*length(MODEL_MATRIX[1].xyz),0.),vec4(z*length(MODEL_MATRIX[2].xyz),0.),MODEL_MATRIX[3]);
 MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment(){
 vec2 uv=vec2(mix(UV.x,1.-UV.x,mir),UV.y);
 vec4 paint=texture(citizen_atlas,(tile+(vec2(1.)+uv*126.)/128.)/atlas_grid);
 ALBEDO=mix(paint.rgb,vec3(1.,.51,.23),impact*.64); ALPHA=paint.a; ALPHA_SCISSOR_THRESHOLD=.43; ROUGHNESS=1.;
}
