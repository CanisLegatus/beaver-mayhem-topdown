shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
uniform vec2 en_origin;
uniform float water_time;
uniform float outer_range = 150.;
uniform vec2 vessel_bow = vec2(0.,1.);
uniform float vessel_speed;
uniform float state = .22;
uniform vec3 sun_direction;
uniform vec3 fog_color : source_color = vec3(.50,.64,.65);
uniform float fog_density = .004;
varying vec2 world_en;
varying float crest;
const vec2 D1=vec2(.315,.949);
const vec2 D2=vec2(-.900,.436);
const vec2 D3=vec2(.755,.656);
const vec2 D4=vec2(.990,-.141);
const vec2 D5=vec2(-.469,-.883);
const vec2 D6=vec2(.591,-.807);
float ph(vec2 p,vec2 d,float l){
 float k=6.28318530718/l;
 return dot(p,d)*k-sqrt(9.81*k)*water_time;
}
vec3 swell(vec2 p){
 p+=vec2(2.4*sin(p.y*.018+p.x*.009),2.1*cos(p.x*.016-p.y*.008));
 float a=ph(p,D1,22.0);
 float b=ph(p,D2,10.0);
 float c=ph(p,D3,5.6);
 float d=ph(p,D4,3.8);
 float e=ph(p,D5,31.);
 float f=ph(p,D6,7.1);
 vec2 slope=.47*.285599*D1*cos(a)+.26*.628319*D2*cos(b)+.12*1.121997*D3*cos(c)+.065*1.653470*D4*cos(d)+.17*.202683*D5*cos(e)+.052*.884956*D6*cos(f);
 return vec3(slope,.47*sin(a)+.26*sin(b)+.12*sin(c)+.065*sin(d)+.17*sin(e)+.052*sin(f))*mix(.18,1.48,state);
}
float h2(vec2 q){
 q=fract(q*vec2(.13279,.11263));q+=dot(q,q.yx+23.1481);return fract((q.x+.7*q.y)*q.x);
}
float n2(vec2 q){
 vec2 i=floor(q);vec2 f=smoothstep(vec2(0.),vec2(1.),fract(q));
 return mix(mix(h2(i),h2(i+vec2(1.,0.)),f.x),mix(h2(i+vec2(0.,1.)),h2(i+1.),f.x),f.y);
}
void vertex(){
 world_en=en_origin+vec2(VERTEX.x,-VERTEX.z);
 vec3 h=swell(world_en);
 VERTEX.y=h.z;
 NORMAL=normalize(vec3(-h.x,1.,h.y));
 crest=h.z;
}
void fragment(){
 vec2 uv=world_en+vec2(.38,.47)*water_time;
 vec3 wave=swell(world_en);
 float detail=1.-smoothstep(15.,95.,length(VERTEX));
 vec2 v=vec2(n2(uv*.72),n2(uv*.61+vec2(15.,7.)))-.5;
 vec2 fine=vec2(n2(uv*2.7+v*.93),n2(uv*2.35-v*.62))-.5;
 vec3 small=normalize(vec3(-wave.x+detail*(v.x*.16+fine.x*.11),1.,wave.y+detail*(v.y*.16+fine.y*.11)));
 NORMAL=normalize((VIEW_MATRIX*vec4(small,0.)).xyz);
 float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
 float flash=pow(max(0.,dot(reflect(-normalize(sun_direction),small),normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz))),48.);
 float cells=.60*n2(uv*.72+v*.64)+.27*n2(uv*2.5+fine*.38)+.13*n2(uv*4.4);
 float foam=smoothstep(.35,.68,crest+cells*.16)*smoothstep(.45,.88,state);
 vec2 offset=world_en-en_origin;
 float aft=-dot(offset,vessel_bow)-4.5;
 float cross=abs(dot(offset,vec2(vessel_bow.y,-vessel_bow.x)));
 float arms=1.-smoothstep(.19,.62,abs(cross-(.43*aft+.63)));
 float trail=(1.-smoothstep(.25,1.3+max(aft,0.)*.065,cross))*.38;
 float wake=smoothstep(.04,1.55,aft)*(1.-smoothstep(20.,46.,aft))*
  smoothstep(.40,3.8,abs(vessel_speed))*(arms+trail)*mix(.48,.91,cells);
 foam=max(foam,wake);
 vec3 core=mix(vec3(.010,.060,.076),vec3(.029,.125,.129),n2(uv*.083)*.83);
 vec3 water=mix(core,fog_color*.55,fresnel);
 vec3 tint=mix(water,vec3(.72,.80,.77),foam);
 float range=length(VERTEX);
 float haze=max(1.-exp(-pow(range*fog_density,1.22)),smoothstep(outer_range*.49,outer_range*.99,range)*.76);
 ALBEDO=mix(tint,fog_color*.72,haze);
 ROUGHNESS=mix(.22,.38,state)+foam*.18;
 SPECULAR=.24;
 EMISSION=mix(vec3(.13,.105,.068)*flash+vec3(.008,.025,.030),fog_color*.23,haze);
}
