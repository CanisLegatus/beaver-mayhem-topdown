shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;

uniform sampler2D catalog : filter_linear, repeat_enable;
uniform sampler2D cloud_atlas : filter_linear, repeat_disable;
uniform vec3 sun_direction;
uniform vec3 moon_direction;
uniform mat3 local_to_equatorial;
uniform float sun_radius;
uniform float moon_radius;
uniform float lunar_fraction;
uniform float solar_mass=1.;

uniform float weather_seconds;
uniform float strike_flash;
uniform vec3 strike_direction = vec3(-.2,.43,-.88);
varying vec3 world_point;

void vertex() { world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }

float hash(vec2 p) {
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
// Kasten & Young 1989 relative optical air mass; altitude in degrees.
float air_mass(float elev) {
 float z=90.-max(elev,0.);
 return 1./(cos(radians(z))+.50572*pow(96.07995-z,-1.6364));
}

void fragment() {
 vec3 ray=normalize(world_point-CAMERA_POSITION_WORLD);
 float altitude=degrees(asin(clamp(ray.y,-1.,1.)));
 float s_elev=degrees(asin(clamp(sun_direction.y,-1.,1.)));
 vec2 oct=.5+.5*ray.xz/max(abs(ray.x)+abs(ray.y)+abs(ray.z),.001);
 vec4 background=texture(cloud_atlas,oct);
 vec3 light=(exp2(background.rgb*log2(46.))-1.)/45.;
 float dark=1.-smoothstep(-18.,-7.,s_elev);
 float h=max(ray.y,0.);
 if (dark>.001 && background.a<.99) {
  vec3 eq=normalize(local_to_equatorial*ray);
  vec2 uv=vec2(atan(eq.y,eq.x)/TAU+.5,.5-asin(clamp(eq.z,-1.,1.))/PI);
  vec3 signals=texture(catalog,uv).rgb;
  vec3 stars=(exp(signals*7.245)-1.)/2000.;
  float glare=1.-lunar_fraction*.60*pow(max(dot(ray,moon_direction),0.),4.)*smoothstep(-.05,.05,moon_direction.y);
  vec3 extinction=exp(-air_mass(altitude)*vec3(.050,.069,.100));
  light+=stars*.14*extinction*dark*glare*(1.-background.a);
 }
 // Disks use the actual measured angular radii. Bound the expensive
 // close-body evaluation to a narrow cone, avoiding it on most sky pixels.
 float sdot=dot(ray,sun_direction);
 if (sdot>.9996 && sun_direction.y>-.025) {
  float sun_angle=length(cross(ray,sun_direction));
  float aa=max(fwidth(sun_angle),.0001);
  float sr=sin(sun_radius);
  float sun_disk=1.-smoothstep(sr-aa*.6,sr+aa*.6,sun_angle);
  light+=sun_disk*exp(-solar_mass*vec3(.050,.087,.16))*78.*(1.-background.a);
 }
 float mdot=dot(ray,moon_direction);
 if (mdot>.9996 && moon_direction.y>-.025) {
  float moon_angle=length(cross(ray,moon_direction));
  float ma=max(fwidth(moon_angle),.0001);
  float mr=sin(moon_radius);
  float disk=1.-smoothstep(mr-ma*.6,mr+ma*.6,moon_angle);
  vec3 lunar_plane=(ray-moon_direction*mdot)/mr;
  vec3 normal=normalize(lunar_plane-moon_direction*sqrt(max(0.,1.-dot(lunar_plane,lunar_plane))));
  float phase=max(dot(normal,sun_direction),0.);
  vec3 eye_loss=exp(-air_mass(altitude)*vec3(.050,.069,.100));
  light=mix(light,vec3(.78,.82,.83)*phase*.22*eye_loss,disk*(1.-background.a));
 }
 if (strike_flash>.004) {
  float glow=pow(max(0.,dot(ray,strike_direction)),3.);
  light+=vec3(.21,.29,.45)*background.a*strike_flash*(.084+glow*.35);
 }
 if (strike_flash>.004) {
  // A bounded discharge channel inside the same cloud field. The flash uses
  // integrated emission, rather than a persistent luminous billboard.
  vec2 ground=normalize(strike_direction.xz)*213.;
  float dh=dot(ray.xz,normalize(ground));
  float range=length(ground)/max(dh,.025);
  float height=range*ray.y/1650.;
  float layer=floor(height*91.);
  float bend=mix(hash(vec2(layer,floor(weather_seconds))),hash(vec2(layer+1.,floor(weather_seconds))),fract(height*91.))-.5;
  float sideways=dot(ray.xz*range,vec2(-ground.y,ground.x)/length(ground));
  float distance_to_channel=abs(sideways-bend*(13.0+height*73.));
  float signal=1.-smoothstep(.10,.62,distance_to_channel);
  float branch1=(height-.136)*425.;
  float branch2=(height-.076)*480.;
  float a=abs(sideways-bend*14.-branch1*.88);
  float b=abs(sideways-bend*16.+branch2*.70);
  signal=max(signal,(1.-smoothstep(.10,.51,a))*step(0.,branch1)*(1.-smoothstep(31.,49.,branch1))*.60);
  signal=max(signal,(1.-smoothstep(.10,.44,b))*step(0.,branch2)*(1.-smoothstep(24.,38.,branch2))*.45);
  float visible=step(.02,height)*(1.-smoothstep(.75,1.,height))*step(.08,dh);
  light+=vec3(.20,.27,.39)*strike_flash*(.022+pow(max(dot(ray,strike_direction),0.),4.)*.21+signal*visible*3.2);
 }
 light*=smoothstep(-2.,.02,altitude);
 vec3 mapped=vec3(1.)-exp(-light*mix(11.0,7.0,dark));
 // Compatibility draws in sRGB. Forward+/Mobile blend linear HDR.
 if (OUTPUT_IS_SRGB) {
  vec3 x=sqrt(mapped), y=sqrt(x), z=sqrt(y);
  vec3 gamma=.662002687*x+.684122060*y-.323583601*z-.022541147*mapped;
  mapped=mix(12.92*mapped,gamma,step(vec3(.0031308),mapped));
 }
 ALBEDO=mapped;
}
