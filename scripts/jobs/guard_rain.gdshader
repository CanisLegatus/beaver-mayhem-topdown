shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float watch_seconds;
uniform float rain_amount;
uniform float flash;
uniform float wind;
uniform bool quarry = false;
varying float id_seed;
varying float height_fade;
varying vec3 world_position;
void vertex() {
 float id = float(INSTANCE_ID);
 id_seed=fract(sin(id*0.672+0.151)*419.71);
 // Inverse exponential distribution of resolved 0.7--4.8 mm drops.
 float rain_rate = mix(5.0,35.0,rain_amount);
 float lambda = 4.1*pow(rain_rate,-.21);
 float diameter = min(4.8,.7-log(max(1.-id_seed,.004))/lambda);
 float speed = 9.65-10.3*exp(-.6*diameter);
 float y = mod(MODEL_MATRIX[3].y - watch_seconds*speed,6.7) + .09;
 vec3 center=vec3(MODEL_MATRIX[3].x+(6.7-y)*wind/speed,y,MODEL_MATRIX[3].z);
 vec3 to_camera=CAMERA_POSITION_WORLD-center;
 vec3 sideways=normalize(vec3(to_camera.z,0.,-to_camera.x)+vec3(.0001,0.,0.));
 world_position=center+VERTEX.x*length(MODEL_MATRIX[0].xyz)*sideways
  +VERTEX.y*length(MODEL_MATRIX[1].xyz)*vec3(-wind/max(speed,2.),1.,.04);
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world_position,1.)).xyz;
 height_fade=smoothstep(.09,.54,y)*(1.-smoothstep(5.5,6.8,y));
}
void fragment() {
 // The authored cabin roof intercepts the surrounding rain field.
 if (quarry && abs(world_position.x)<2.12 && world_position.z>0.02 && world_position.z<4.13 && world_position.y<2.66) discard;
 if (!quarry && abs(world_position.x)<2.78 && world_position.z> -4.48 && world_position.z< -.88 && world_position.y<2.51) discard;
 float tail=smoothstep(0.,.13,UV.y)*(1.-smoothstep(.50,1.,UV.y));
 ALBEDO=mix(vec3(.44,.55,.69),vec3(.65,.73,.77),id_seed)+vec3(.35,.43,.52)*flash;
 ALPHA=height_fade*tail*mix(.22,.74,id_seed)*rain_amount*step(id_seed,mix(.37,1.,rain_amount));
}
