shader_type spatial;

// Each original Sculta finish uses one of sixteen wrapped cells. UV2 stores
// cell, light circuit and metalness. Vertex tint retains baked ambient detail.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool front = true;
varying vec2 origin;
varying float light;

void vertex(){
 float packed_id = round(UV2.x);
 float tile = mod(packed_id,16.);
 float circuit = floor(packed_id / 16.);
 origin = vec2(mod(tile,4.),floor(tile/4.));
 light = circuit == 1. || (front && circuit == 2.) || (!front && circuit == 3.) ? 1.0 : 0.0;
 if (circuit >= 2. && light < .5) COLOR.rgb = vec3(.09);
}

void fragment(){
 vec2 p = (origin * 256. + 4. + fract(UV) * 248.) / 1024.;
 vec2 axis_x = clamp(dFdx(UV) * (248./1024.), vec2(-.007),vec2(.007));
 vec2 axis_y = clamp(dFdy(UV) * (248./1024.), vec2(-.007),vec2(.007));
 vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
 ALBEDO = tint * textureGrad(atlas,p,axis_x,axis_y).rgb;
 ROUGHNESS = COLOR.a;
 METALLIC = UV2.y;
 EMISSION = tint * light;
}
