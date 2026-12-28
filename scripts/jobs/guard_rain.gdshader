shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float watch_seconds;
uniform float rain_amount;
uniform float flash;
uniform vec2 wind_velocity;
uniform vec2 wind_displacement;
uniform bool quarry = false;
varying float id_seed;
varying float height_fade;
varying vec3 world_position;
void vertex() {
 float id = float(INSTANCE_ID);
 id_seed=fract(sin(id*0.672+0.151)*419.71);
 // Resolved, optically prominent drops keep their diameter for their life:
 // changing rain intensity changes visibility, never the existing fall phase.
 // Atlas et al. (1973), empirical fit to Gunn & Kinzer (1949), mm -> m/s.
 float diameter = mix(1.25,4.8,pow(id_seed,1.35));
 float speed = 9.65-10.3*exp(-.6*diameter);
 float y = mod(MODEL_MATRIX[3].y - watch_seconds*speed,6.7) + .09;
 vec2 lower=quarry?vec2(-16.,-27.):vec2(-10.6,-23.);
 vec2 upper=quarry?vec2(16.,5.):vec2(10.6,5.8);
 vec2 xz=lower+mod(MODEL_MATRIX[3].xz-lower+wind_displacement,upper-lower);
 vec3 center=vec3(xz.x,y,xz.y);
 vec3 to_camera=CAMERA_POSITION_WORLD-center;
 vec3 sideways=normalize(vec3(to_camera.z,0.,-to_camera.x)+vec3(.0001,0.,0.));
 // Approximately 1/40 sec of world-space trail; not stationary elongated
 // rods. Its exact angle follows the horizontal and downward velocities.
 vec3 trail=vec3(-wind_velocity.x,speed,-wind_velocity.y)*.025;
 world_position=center+VERTEX.x*length(MODEL_MATRIX[0].xyz)*sideways
  +VERTEX.y*length(MODEL_MATRIX[1].xyz)*trail;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world_position,1.)).xyz;
 vec2 edge=min(xz-lower,upper-xz);
 height_fade=smoothstep(.09,.54,y)*(1.-smoothstep(5.5,6.8,y))*smoothstep(0.,.6,min(edge.x,edge.y));
}
void fragment() {
 // The authored cabin roof intercepts the surrounding rain field.
 if (quarry && abs(world_position.x)<2.12 && world_position.z>0.02 && world_position.z<4.13 && world_position.y<2.66) discard;
 if (!quarry && abs(world_position.x)<2.78 && world_position.z> -4.48 && world_position.z< -.88 && world_position.y<2.51) discard;
 float tail=smoothstep(0.,.13,UV.y)*(1.-smoothstep(.50,1.,UV.y));
 ALBEDO=mix(vec3(.44,.55,.69),vec3(.65,.73,.77),id_seed)+vec3(.35,.43,.52)*flash;
 ALPHA=height_fade*tail*mix(.22,.74,id_seed)*rain_amount*step(id_seed,mix(.37,1.,rain_amount));
}
