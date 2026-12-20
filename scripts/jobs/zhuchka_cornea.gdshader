shader_type spatial;
// A small corneal ray evaluator. No screen grab or screen-space readback.
// Geometry owns the iris/cavity and occlusion; this surface remaps the iris
// read through the corneal thickness using two Snell interfaces.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled, diffuse_lambert;
uniform float side=1.;
varying vec3 local_p;
varying vec3 world_p;
varying vec3 world_x;
varying vec3 world_y;
varying vec3 world_z;
uniform vec3 panel_center;
uniform vec3 panel_right;
uniform vec3 panel_up;
uniform vec2 panel_half;
uniform vec3 panel_rgb;
uniform float panel_radiance=0.;
uniform vec3 practical_center;
uniform vec3 practical_rgb;
uniform float practical_radius=.026;
uniform float practical_radiance=0.;

varying vec3 xv;
varying vec3 yv;
varying vec3 zv;
const float R_OUT=8.80;
const float R_IN=8.169;
const float XC=4.432;
const float RI_CORNEA=1.376;
const float RI_AQUEOUS=1.336;
const float PUPIL=4.95;
const float LIMBUS=8.60;
uniform vec3 iris_brown:source_color=vec3(.39,.219,.119);
uniform vec3 iris_limbus:source_color=vec3(.15,.077,.045);
uniform vec3 pupil_dark:source_color=vec3(.064,.037,.026);
uniform vec3 sclera_dark:source_color=vec3(.20,.112,.080);
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 world_x=normalize(MODEL_MATRIX[0].xyz);world_y=normalize(MODEL_MATRIX[1].xyz);world_z=normalize(MODEL_MATRIX[2].xyz);
 local_p=VERTEX*1000.;
 xv=normalize(MODELVIEW_MATRIX[0].xyz);
 yv=normalize(MODELVIEW_MATRIX[1].xyz);
 zv=normalize(MODELVIEW_MATRIX[2].xyz);
}
float iris_x(float r){
 if(r<5.55){return mix(8.95,9.17,smoothstep(4.95,5.55,r));}
 float k=r-5.55;
 return 9.17-.321*k*k-.080*k;
}
vec2 slice_coord(vec3 p,vec3 axis){
 float x=dot(p,axis);
 return vec2(x,length(p-axis*x));
}
void fragment(){
 vec3 axis=normalize(vec3(.95,0.,.312*side));
 vec3 center=axis*XC;
 vec3 v_world_local=normalize(vec3(dot(xv,VIEW),dot(yv,VIEW),dot(zv,VIEW)));
 vec3 ray=-v_world_local;
 vec3 front_normal=normalize(local_p-center);
 vec3 glass_ray=refract(ray,front_normal,1./RI_CORNEA);
 vec3 oc=local_p-center;
 float q=dot(oc,glass_ray);
 float d=q*q-dot(oc,oc)+R_IN*R_IN;
 vec3 out_color=sclera_dark;
 if(d>=0.&&q<0.){
  float t_inner=-q-sqrt(d);
  vec3 p=local_p+glass_ray*max(t_inner,0.);
  vec3 through=refract(glass_ray,normalize(p-center),RI_CORNEA/RI_AQUEOUS);
  if(dot(through,axis)<-.04){
   float t0=0.;
   float t_end=min(18.,max(1.,(dot(p,axis)-5.9)/(-dot(through,axis))));
   float t1=t_end;
   bool crossed=false;
   for(int i=1;i<=9;i++){
    float s=t_end*float(i)/9.;
    vec2 k=slice_coord(p+through*s,axis);
    if(k.x<=iris_x(k.y)&&k.y<=LIMBUS+.12){t1=s;crossed=true;break;}
    t0=s;
   }
   if(crossed){
    for(int i=0;i<5;i++){
     float s=(t0+t1)*.5;
     vec2 k=slice_coord(p+through*s,axis);
     if(k.x>iris_x(k.y))t0=s;else t1=s;
    }
    vec3 h=p+through*((t0+t1)*.5);
    float rad=slice_coord(h,axis).y;
    float az=atan(dot(h,vec3(0.,1.,0.)),dot(h,cross(axis,vec3(0.,1.,0.))));
    float str=(sin(az*43.+rad*2.7)+sin(az*97.+rad*3.6))*.022;
    float rim=smoothstep(6.95,LIMBUS,rad);
    vec3 band=mix(iris_brown,iris_limbus,rim)*(1.+str);
    out_color=mix(pupil_dark,band,smoothstep(PUPIL-.08,PUPIL+.08,rad));
   }
  }
 }
 ALBEDO=out_color;
 // Remain transparent to anatomy around the cornea's far limbal boundary.
 float r=slice_coord(local_p,axis).y;
 ALPHA=1.-smoothstep(8.43,8.60,r);
 // Finite real light emitter coordinates, in metres; no baked highlight, probe or screen copy.
 vec3 wn=normalize(mat3(world_x,world_y,world_z)*front_normal);
 vec3 wv=normalize(CAMERA_POSITION_WORLD-world_p);
 vec3 wr=reflect(-wv,wn);
 vec3 pn=normalize(cross(panel_right,panel_up));
 float den=dot(wr,pn);
 vec3 rad=vec3(0.);
 if(abs(den)>.0001){
  float t=dot(panel_center-world_p,pn)/den;
  if(t>0.){
   vec3 v=world_p+t*wr-panel_center;
   vec2 xy=vec2(dot(v,panel_right),dot(v,panel_up));
   float width=max(.003,.018*t);
   vec2 edge=smoothstep(-vec2(width),vec2(width),panel_half-abs(xy));
   float sash=.63+.37*smoothstep(.002,.007,abs(xy.x-.008));
   rad+=panel_radiance*panel_rgb*edge.x*edge.y*sash;
  }
 }
 vec3 lamp=practical_center-world_p;float along=dot(lamp,wr);
 if(along>0.){float rdist=length(lamp-wr*along);rad+=practical_rgb*practical_radiance*(1.-smoothstep(.80*practical_radius,1.18*practical_radius,rdist));}
 float base_f=pow((RI_CORNEA-1.)/(RI_CORNEA+1.),2.);
 float angular_f=base_f+(1.-base_f)*pow(1.-clamp(dot(wv,wn),0.,1.),5.);
 EMISSION=rad*angular_f;
 ROUGHNESS=.075;
}
void light(){
 vec3 h=normalize(LIGHT+VIEW);
 float ndh=max(dot(NORMAL,h),0.);
 float ndl=max(dot(NORMAL,LIGHT),0.);
 float vdh=max(dot(VIEW,h),0.);
 float f0=pow((RI_CORNEA-1.0)/(RI_CORNEA+1.0),2.0);
 float fresnel=f0+(1.-f0)*pow(1.-vdh,5.);
 float gloss=pow(ndh,21.)+.23*pow(ndh,7.);
 DIFFUSE_LIGHT+=ALBEDO*(.36+.64*ndl)*LIGHT_COLOR*ATTENUATION/PI;
 SPECULAR_LIGHT+=LIGHT_COLOR*(.16*gloss*fresnel*ndl)*ATTENUATION;
}
