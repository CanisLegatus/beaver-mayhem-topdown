shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float surge : hint_range(0.0,1.0) = 0.0;
uniform float tunnel : hint_range(0.0,0.95) = 0.0;
uniform float darken : hint_range(0.0,1.0) = 0.0;
uniform float gold : hint_range(0.0,1.0) = 0.0;
uniform vec2 focus_uv = vec2(0.5);

void fragment(){
 vec2 d = SCREEN_UV-focus_uv;
 vec2 center = clamp(focus_uv+d*(1.0-tunnel),vec2(0.002),vec2(0.998));
 vec2 split = d*(0.012+0.052*surge)*surge;
 vec3 crisp=vec3(texture(screen,center+split).r, texture(screen,center).g, texture(screen,center-split).b);
 vec3 glaze=textureLod(screen, center-d*0.018*surge, 2.4+surge*1.7).rgb;
 crisp=mix(crisp,glaze,0.35*surge)+max(glaze-0.18,0.0)*surge*0.42;
 float v=smoothstep(0.16,0.71,length(d*vec2(0.88,1.04)));
 crisp*=1.0-v*(0.60*surge);
 crisp=mix(crisp, vec3(0.43,0.24,0.09)+crisp*0.64, gold*0.8);
 crisp*=1.0-darken;
 COLOR=vec4(clamp(crisp,0.0,1.0),1.0);
}
