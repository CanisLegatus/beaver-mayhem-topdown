shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform vec3 color : source_color=vec3(.29,.357,.351);
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 ray=normalize(world_p-CAMERA_POSITION_WORLD);
 if(ray.y>.0035){discard;}
 ALBEDO=mix(color*.88,color,1.-smoothstep(-.003,0.065,-ray.y));
}
