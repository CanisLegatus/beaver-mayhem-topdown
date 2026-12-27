shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float time_seconds;
uniform float rain_amount;
uniform float flash;
varying float seed_id;
void vertex(){seed_id=float(INSTANCE_ID);}
void fragment(){
 float phase=fract(time_seconds*(1.16+fract(seed_id*.618)*1.25)+fract(seed_id*.75487766));
 float rho=length((UV-.5)*2.);
 float radius=mix(.05,.81,phase);
 float ripple=1.-smoothstep(.017,.086,abs(rho-radius));
 float crown=exp(-rho*rho*42.)*(1.-smoothstep(.0,.13,phase));
 float lifespan=(1.-smoothstep(.21,.47,phase))*(.36+.64*rain_amount);
 ALBEDO=vec3(.39,.50,.62)+vec3(.35,.47,.60)*flash;
 ALPHA=(ripple*.34+crown*.44)*lifespan*rain_amount;
}
