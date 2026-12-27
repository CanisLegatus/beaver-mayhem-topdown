shader_type spatial;
render_mode cull_disabled;
varying vec3 paint;
uniform float metal;
uniform float gloss;
uniform float weathering = .8;
uniform bool deck_plank = false;
varying vec3 loc;
float hash(vec3 v){
 v=fract(v*.1031);v+=dot(v,v.yzx+33.33);return fract((v.x+v.z)*v.y);
}
float noise(vec3 v){
 vec3 i=floor(v),f=smoothstep(vec3(0.),vec3(1.),fract(v));
 return mix(mix(mix(hash(i),hash(i+vec3(1.,0.,0.)),f.x),mix(hash(i+vec3(0.,1.,0.)),hash(i+vec3(1.,1.,0.)),f.x),f.y),
  mix(mix(hash(i+vec3(0.,0.,1.)),hash(i+vec3(1.,0.,1.)),f.x),mix(hash(i+vec3(0.,1.,1.)),hash(i+vec3(1.,1.,1.)),f.x),f.y),f.z);
}
void vertex(){loc=VERTEX;paint=COLOR.rgb;}
void fragment(){
 float dirt=noise(loc*5.7+.17)+.36*noise(loc*27.3);
 float runoff=noise(loc*vec3(5.,.97,7.)+vec3(3.1,.4,.7));
 float pore=noise(loc*45.9);
 float salt=smoothstep(.72,1.04,dirt)*.25*weathering;
 float worn=smoothstep(.61,.96,runoff)*smoothstep(.47,.81,pore)*weathering;
 float low=1.-smoothstep(.0,1.6,loc.y);
 vec3 toned=paint*mix(1.0,.62,weathering*(dirt*.21+worn*.44+low*.12));
 if (deck_plank) {
  float band=floor((loc.x+2.5)*7.);
  float fibre=noise(vec3(loc.x*91.+band*7.,loc.y*6.,loc.z*2.7+band))*noise(vec3(loc.x*37.,.3,loc.z*1.13));
  float abrasion=noise(loc*vec3(3.4,1.,2.2));
  float grain=sin((loc.x+noise(loc*vec3(11.9,2.,1.9))*.052)*304.);
  toned=mix(vec3(.23,.18,.107),vec3(.59,.51,.36),.32+.30*abrasion+fibre*.37)+vec3(.021)*grain;
  toned*=mix(.78,1.08,smoothstep(.15,.80,noise(vec3(band,.3,2.4))));
 }
 ALBEDO=mix(toned,vec3(.69,.66,.57),salt*mix(.48,.82,low));
 ROUGHNESS=clamp(1.-gloss+.07*dirt+.17*worn,.18,.99);
 METALLIC=metal;
}
