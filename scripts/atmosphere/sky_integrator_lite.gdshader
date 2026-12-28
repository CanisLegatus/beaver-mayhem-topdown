shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Vertically integrated, pre-baked density columns. The clear-air lookup,
// scientific solar/lunar directions and sky composite are unchanged.
uniform sampler2D radiance : filter_linear, repeat_disable;
uniform sampler2D optical_layers : filter_linear, repeat_enable;
uniform vec3 sun_direction;
uniform float weather_seconds;
uniform float cloud_cover;
uniform vec2 atlas_size=vec2(768.,768.);
uniform float formation=1.;
uniform float world_seed=0.;
vec3 clear_radiance(float elev,float sun_elev,float azimuth_cos) {
 float set=clamp(azimuth_cos*.5+.5,0.,1.)*16.;
 float x=1.5+clamp(elev/90.,0.,1.)*39.;
 float y=.5+clamp((sun_elev+24.)/72.,0.,1.)*71.;
 vec2 left=vec2((floor(set)*42.+x)/714.,y/72.);
 vec2 right=vec2((min(floor(set)+1.,16.)*42.+x)/714.,y/72.);
 vec3 a=texture(radiance,left).rgb;
 vec3 b=texture(radiance,right).rgb;
 return (exp(mix(a,b,fract(set))*9.70412)-1.)/16384.;
}
float shell_distance(float h,float radius,float dy) {
 return -radius*dy+sqrt((radius*dy)*(radius*dy)+h*(2.*radius+h));
}

float air_mass(float elev) {
 float z=90.-max(elev,0.);
 return 1./(cos(radians(z))+.50572*pow(96.07995-z,-1.6364));
}

float column_depth(vec4 layers) {
 return mix(mix(layers.r,layers.g,smoothstep(1.,2.,formation)),layers.b,smoothstep(2.,3.,formation));
}
void fragment() {
 vec2 xy=2.*FRAGCOORD.xy/atlas_size-1.;
 vec3 ray=normalize(vec3(xy.x,max(0.,1.-abs(xy.x)-abs(xy.y)),xy.y));
 float altitude=degrees(asin(clamp(ray.y,0.,1.)));
 float s_elev=degrees(asin(clamp(sun_direction.y,-1.,1.)));
 float caz=dot(ray.xz,sun_direction.xz)/max(length(ray.xz)*length(sun_direction.xz),.0001);
 vec3 sky=clear_radiance(altitude,s_elev,caz);
 float dark=1.-smoothstep(-18.,-7.,s_elev);
 sky+=vec3(.00016,.00024,.00032)*dark*(1.+.65*exp(-ray.y*7.));
 float td=clamp(-s_elev-5.,0.,10.);
 vec3 ms=vec3(11.40,11.84,11.84)+td*vec3(1.567,1.518,1.411)-td*td*vec3(.064,.057,.041);
 sky=max(sky,.017*pow(vec3(10.),-.4*(ms-vec3(11.84)))*smoothstep(1.2,5.,-s_elev)
     *(1.-smoothstep(14.5,17.,-s_elev))*(1.+.27*(1.-ray.y)));
 float high_t=shell_distance(7200.,6371000.,ray.y);
 vec2 high_uv=(ray.xz*high_t-vec2(24.,12.)*weather_seconds)/14000.;
 vec2 sheared=vec2(dot(high_uv,vec2(.31,.95))*.85,dot(high_uv,vec2(-.95,.31))*2.2);
 float ice=texture(optical_layers,sheared+vec2(.13,world_seed*.031)).a;
 float high_opacity=smoothstep(.55,.79,ice)*smoothstep(.15,.43,ray.y)*.19*smoothstep(.16,1.1,formation)*(1.-cloud_cover);
 vec3 ice_lit=(.023+.085*pow(max(0.,dot(ray,sun_direction)),6.))
    *smoothstep(-10.,10.,s_elev)*vec3(.76,.86,1.);
 sky+=high_opacity*ice_lit;
 float trans=1.;
 vec3 emitted=vec3(0.);
 if (ray.y>.034 && formation>.01) {
  float transition=smoothstep(1.,2.,formation);
  float tower=smoothstep(2.,3.,formation);
  float base_m=mix(1600.,1000.,transition)+700.*tower;
  float t=shell_distance(base_m,6371000.,ray.y);
  vec2 seed=vec2(world_seed*.013,world_seed*.021);
  vec2 uv=(ray.xz*t-vec2(8.7,4.2)*weather_seconds)/mix(10500.,16000.,transition+tower*.55)+seed;
  vec2 other=vec2(dot(uv,vec2(.87,.49)),dot(uv,vec2(-.49,.87)))*.713+vec2(.37,.21);
  float primary=column_depth(texture(optical_layers,uv));
  float secondary=column_depth(texture(optical_layers,other));
  float density=primary*.76+secondary*.24;
  float sun_side=column_depth(texture(optical_layers,uv+sun_direction.xz*.052));
  float self_shadow=exp(-mix(3.,7.,cloud_cover)*max(.0,density*.38+sun_side*.62));
  float tau=7.8*density*mix(.8,2.2,cloud_cover)/max(ray.y,.20);
  float opacity=1.-exp(-tau);
  opacity*=smoothstep(0.,1.,formation)*smoothstep(.034,.12,ray.y)*(1.-smoothstep(20500.,25800.,t));
  trans=1.-opacity;
  float lit=smoothstep(-10.,10.,s_elev);
  vec3 beam=exp(-air_mass(s_elev+2.25)*vec3(.039,.071,.135));
  vec3 sky_fill=clear_radiance(56.,s_elev,0.)*.6+vec3(.00017,.00024,.00038);
  float forward=pow(max(dot(ray,sun_direction),0.),8.);
  vec3 neutral_fill=sky_fill+(.017+.014*clamp(density,0.,1.))*(1.-cloud_cover)*lit*vec3(.68,.82,1.);
  vec3 grazing=beam*lit*(.014+.30*self_shadow+.15*forward*self_shadow);
  emitted=opacity*(neutral_fill+grazing)*mix(1.,.51,cloud_cover);
 }
 COLOR=vec4(log2(vec3(1.)+(sky*trans+emitted)*45.)/log2(46.),1.-trans);
}
