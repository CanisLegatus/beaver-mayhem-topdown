shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
varying vec3 local_p;
varying float heat_cell;

float hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
 vec2 i=floor(p);
 vec2 f=fract(p);
 vec2 s=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),s.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),s.x),s.y);
}
void vertex(){
 local_p=VERTEX;
 heat_cell=step(.24,COLOR.g);
 float rise=clamp((VERTEX.y-2.20)/.56,0.,1.);
 if(heat_cell<.5) VERTEX.z+=sin(TIME*.8+local_p.y*4.)*rise*.043;
}
void fragment(){
 // Both flame and smoke occupy one small head-local effect surface, no particles or
 // real-time lights. The cavities and forebody occlude this behind the bone.
 float d=length(VERTEX);
 float edge=pow(clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),1.45);
 if(heat_cell>.5){
  float y=(local_p.y-1.833)*1.69;
  float x=(abs(local_p.z)-.91)*1.82;
  vec2 q=vec2(x*3.48+sign(local_p.z)*1.81,y*4.9-TIME*1.63);
  float large=noise2(q),fine=noise2(q*vec2(2.42,1.66)+vec2(large*.71,-TIME*.52));
  float spark=noise2(q*vec2(5.1,2.8)+vec2(fine,-TIME*.7));
  float shape=.82+y*(-.89)-abs(x-.103*y)*(1.08+1.39*y)
             +(large-.47)*(.43+y*.40)+(fine-.50)*.29+(spark-.54)*.13;
  float flame=smoothstep(.22,.69,shape);
  float band=smoothstep(.035,.13,y)*(1.-smoothstep(.72,.93,y));
  float heart=clamp(.24+(shape-.35)*.72+(spark-.47)*.33-y*.16,0.,.90);
  vec3 heat=mix(vec3(.39,.022,.004),vec3(1.,.35,.043),heart);
  ALPHA=flame*band*(.46+.47*edge)*(1.-smoothstep(27.,48.,d));
  ALBEDO=heat*(.84+.54*flame);
 }else{
  float flow=.51+.29*sin(local_p.y*12.-TIME*1.35+sin(local_p.z*14.+TIME*.9));
  float tongue=smoothstep(2.16,2.35,local_p.y)*(1.-smoothstep(2.48,2.825,local_p.y));
  ALPHA=.23*tongue*edge*flow*(1.-smoothstep(9.,19.,d));
  ALBEDO=vec3(.11,.079,.062);
 }
}
