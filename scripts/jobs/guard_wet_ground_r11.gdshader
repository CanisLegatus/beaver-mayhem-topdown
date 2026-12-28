shader_type spatial;
render_mode blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
uniform float flash;
uniform bool broad_wetness=false;
varying float patch_id;
void vertex(){patch_id=float(INSTANCE_ID);}
void fragment(){
 vec2 p=2.*(UV-vec2(.5));float theta=atan(p.y,p.x);
 float shore=length(p)+.10*sin(6.*theta+patch_id)+.067*cos(9.*theta-patch_id);
 float flood=mix(.32,1.,sqrt(clamp(wetness,0.,1.)));
 float edge=1.-smoothstep(.72,.96,shore/flood);
 float ripple=sin(21.*length((p-vec2(.12,-.14))*vec2(.8,1.5))-watch_seconds*15.+patch_id);
 // Actual direct light contributes specular highlights; unlike unshaded
 // decorative glare it cannot glow behind guard blackout.
 ALBEDO=mix(vec3(.095,.107,.116),vec3(.16,.18,.19),rain_amount*.25);
 ROUGHNESS=clamp(.17+.16*rain_amount+.035*ripple*rain_amount,.12,.43);
 METALLIC=.02;SPECULAR=.70;
 ALPHA=edge*wetness*.68;
 NORMAL_MAP=vec3(.5+.045*ripple*rain_amount,.5+.025*cos(ripple*3.)*rain_amount,1.);
 NORMAL_MAP_DEPTH=.25;
}
