shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
varying float patch_id;
void vertex(){ patch_id=float(INSTANCE_ID); }
void fragment(){
 vec2 p=2.*(UV-vec2(.5)); float theta=atan(p.y,p.x);
 float shore=length(p)+.1*sin(6.*theta+patch_id)+.067*cos(9.*theta-patch_id);
 float edge=1.-smoothstep(.72,.96,shore);
 float glare=exp(-19.*pow(p.x+sin(p.y*3.+patch_id)*.14,2.))*(.55+.45*cos(p.y*4.));
 float rings=sin(21.*length((p-vec2(.12,-.14))*vec2(.8,1.5))-watch_seconds*15.+patch_id);
 ALBEDO=mix(vec3(.079,.104,.129),vec3(.49,.40,.31),glare*.59);
 ALBEDO+=vec3(.037,.045,.054)*max(rings,0.)*rain_amount;
 ALPHA=edge*wetness*(.35+.30*glare);
}
