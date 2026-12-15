shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float surge : hint_range(0.0,1.0) = 0.0;
uniform float tunnel : hint_range(0.0,0.95) = 0.0;
uniform float darken : hint_range(0.0,1.0) = 0.0;
uniform float gold : hint_range(0.0,1.0) = 0.0;
uniform float spin_blur : hint_range(0.0,1.0) = 0.0;
uniform vec2 focus_uv = vec2(0.5);

void fragment(){
 vec2 d = SCREEN_UV-focus_uv;
 vec2 center = clamp(focus_uv+d*(1.0-tunnel),vec2(0.002),vec2(0.998));
 vec2 split = d*(0.012+0.052*surge)*surge;
 vec3 crisp=vec3(texture(screen,center+split).r, texture(screen,center).g, texture(screen,center-split).b);
 vec3 glaze=textureLod(screen, center-d*0.018*surge, 2.4+surge*1.7).rgb;
 crisp=mix(crisp,glaze,0.35*surge)+max(glaze-0.18,0.0)*surge*0.42;
 // Short rotational after-image, without brightness flashes.
 if (spin_blur > 0.01) {
   vec2 aspect=vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
   vec2 arm=(center-focus_uv)*aspect;
   vec3 wheel=crisp*.30;
   for (int i=1;i<=4;i++) {
     float a=float(i)*.095*spin_blur;
     vec2 turned=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*arm;
     wheel+=texture(screen,clamp(focus_uv+turned/aspect,vec2(.002),vec2(.998))).rgb*(.235-float(i)*.024);
   }
   crisp=mix(crisp,wheel,spin_blur*smoothstep(.06,.52,length(arm))*.76);
 }
 float v=smoothstep(0.16,0.71,length(d*vec2(0.88,1.04)));
 crisp*=1.0-v*(0.60*surge);
 crisp=mix(crisp, vec3(0.43,0.24,0.09)+crisp*0.64, gold*0.8);
 crisp*=1.0-darken;
 COLOR=vec4(clamp(crisp,0.0,1.0),1.0);
}
