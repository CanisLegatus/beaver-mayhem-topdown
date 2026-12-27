shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D radiance : filter_linear, repeat_disable;
uniform sampler3D cloud_density : filter_linear, repeat_enable;
uniform int cloud_steps = 10;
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
float cloud_density_at(vec3 p,float height,vec2 wind,float footprint) {
 float v=clamp(height,0.,1.);
 float style_layer=smoothstep(1.,2.,formation)*(1.-smoothstep(2.1,3.,formation));
 float tower=smoothstep(2.,3.,formation);
 float profile=smoothstep(.01,.20,v)*(1.-smoothstep(mix(.55,.38,style_layer),.99,v));
 float s=mix(7800.,15500.,style_layer+tower*.7);
 vec3 origin=vec3(world_seed*.013,0.,world_seed*.021);
 vec3 uv=vec3((p.x-wind.x-v*tower*1000.)/s,v*.71+.12,(p.z-wind.y)/s)+origin;
 float humidity=texture(cloud_density,uv).r;
 float detail=humidity;
 if (cloud_steps>=10) detail=texture(cloud_density,uv*2.7+vec3(.11,.29,.43)).r;
 float threshold=mix(.575,.41,style_layer+tower*.86)-.12*cloud_cover+.13*abs(v-.42);
 float liquid=smoothstep(threshold,threshold+.14,humidity+mix(.21,0.,footprint)*(detail-humidity));
 return liquid*profile*mix(.0042,.012,cloud_cover)*smoothstep(0.,1.,formation);
}
float shell_distance(float h,float radius,float dy) {
 return -radius*dy+sqrt((radius*dy)*(radius*dy)+h*(2.*radius+h));
}

float air_mass(float elev) {
 float z=90.-max(elev,0.);
 return 1./(cos(radians(z))+.50572*pow(96.07995-z,-1.6364));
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
 // Thin high ice layer; analytic extinction based on a decorrelated slice
 // through the observed-height range. Low clouds composite on top.
 float high_y=smoothstep(.15,.43,ray.y);
 float high_t=shell_distance(7200.,6371000.,ray.y);
 vec2 high_uv=(ray.xz*high_t-vec2(24.,12.)*weather_seconds)/14000.;
 vec2 sheared=vec2(dot(high_uv,vec2(.31,.95))*.85,dot(high_uv,vec2(-.95,.31))*2.2);
 float ice=texture(cloud_density,vec3(sheared,.863+world_seed*.031)).r;
 float ice_opacity=smoothstep(.55,.79,ice)*high_y*.19*smoothstep(.16,1.1,formation)*(1.-cloud_cover);
 vec3 ice_lit=(.023+.085*pow(max(0.,dot(ray,sun_direction)),6.))
    *smoothstep(-10.,10.,s_elev)*vec3(.76,.86,1.);
 sky+=ice_opacity*ice_lit;
 vec3 emitted=vec3(0.);
 float trans=1.;
 if (ray.y>.034 && formation>.01) {
  float lit=smoothstep(-10.,10.,s_elev);
  vec3 beam=exp(-air_mass(s_elev+2.25)*vec3(.039,.071,.135));
  float forward=pow(max(dot(ray,sun_direction),0.),8.);
  vec3 sky_fill=clear_radiance(56.,s_elev,0.)*.6+vec3(.00017,.00024,.00038);
  float radius=6371000.;
  float transition=smoothstep(1.,2.,formation);
  float tower=smoothstep(2.,3.,formation);
  float base_m=mix(1150.,710.,transition)-220.*tower;
  float thick=mix(2200.,940.,transition)+6500.*tower;
  float near_edge=shell_distance(base_m,radius,ray.y);
  float far_edge=min(shell_distance(base_m+thick,radius,ray.y),26000.);
  float ds=max(0.,far_edge-near_edge)/float(cloud_steps);
  vec2 wind=vec2(8.7,4.2)*weather_seconds;
  // Decorrelation changes continuously between cache texels. Dense decks
  // converge to midpoint quadrature: no dither/grain on thick gray stratus.
  vec3 jitter_ray=ray*1.76+vec3(.244,.105,.197);
  float jitter=texture(cloud_density,jitter_ray).r-.5;
  float phase=.5+jitter*.9*(1.-smoothstep(1.05,2.1,formation));
  float footprint=smoothstep(220.,775.,ds);
  for (int i=0;i<10;i++) {
   if (i>=cloud_steps) break;
   float d=near_edge+(float(i)+phase)*ds;
   vec3 p=vec3(0.,1.56,-8.)+ray*d;
   float altitude_m=ray.y*d+dot(ray.xz,ray.xz)*d*d/(2.*radius);
   float height=(altitude_m-base_m)/thick;
   float beta=cloud_density_at(p,height,wind,footprint);
   if (beta>.000003) {
    vec3 towards=p+sun_direction*570.;
    float beta_to_light=cloud_density_at(towards,height+sun_direction.y*570./thick,wind,footprint);
    float self_shadow=exp(-570.*(.29*beta+.71*beta_to_light));
    float opacity=1.-exp(-beta*ds);
    // Entrainment and vertical variance make remote aerosol tint less uniform.
    vec3 neutral_fill=sky_fill+(.017+.014*height)*(1.-cloud_cover)*lit*vec3(.68,.82,1.);
    vec3 grazing=beam*lit*(.014+.30*self_shadow+.15*forward*self_shadow);
    vec3 lighting=(neutral_fill+grazing)*mix(1.,.51,cloud_cover);
    emitted+=trans*opacity*lighting;
    trans*=1.-opacity;
    if (trans<.025) break;
   }
  }
  float near_fade=smoothstep(.034,.12,ray.y)*(1.-smoothstep(20500.,25800.,near_edge));
  emitted*=near_fade;
  trans=mix(1.,trans,near_fade);
 }
 COLOR=vec4(log2(vec3(1.)+(sky*trans+emitted)*45.)/log2(46.),1.-trans);
}
