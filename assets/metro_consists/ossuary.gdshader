shader_type spatial;

// Each original Sculta finish uses one of sixteen wrapped cells. UV2 stores
// cell, light circuit and metalness. Vertex tint retains baked ambient detail.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool front = true;
varying vec2 origin;
varying float light;
varying vec3 local_p;
varying float furnace;
varying float coal;


void vertex(){
 float packed_id = round(UV2.x);
 float tile = mod(packed_id,16.);
 float circuit = floor(packed_id / 16.);

 furnace = step(3.9, circuit);
 coal = step(4.9, circuit);
 local_p = VERTEX;
 origin = vec2(mod(tile,4.),floor(tile/4.));
 light = circuit == 1. || (front && circuit == 2.) || (!front && circuit == 3.) || furnace > .5 ? 1.0 : 0.0;
 if (circuit >= 2. && circuit < 4. && light < .5) COLOR.rgb = vec3(.09);
}

void fragment(){
 vec2 p = (origin * 256. + 4. + fract(UV) * 248.) / 1024.;
 vec2 axis_x = clamp(dFdx(UV) * (248./1024.), vec2(-.007),vec2(.007));
 vec2 axis_y = clamp(dFdy(UV) * (248./1024.), vec2(-.007),vec2(.007));
 vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
 ALBEDO = tint * textureGrad(atlas,p,axis_x,axis_y).rgb;
 ROUGHNESS = COLOR.a;
 METALLIC = UV2.y;
 // Mobile-safe, no particles, realtime shadow or per-candle nodes. Flames vary under 12%.
 float fire = sin(TIME * 2.8 + local_p.x * 2.3 + local_p.y * 5.2 + local_p.z * 6.1);
 float warm = max(0., 1. - abs(local_p.z) / 2.6);
 if (furnace > .5){
  // Procedural dark gaps in the baked flame tongues and slow, bounded ember drift.
  // No casts, screen blur, dynamic lights, particles, or pure white plateau.
  float belt = sin(local_p.y * 24.9 - TIME * 2.2 + sin(local_p.z * 16. + local_p.x * 17.) * 1.15);
  float breakup = .60 + .22 * belt + .14 * sin(local_p.y * 52.3 - local_p.x * 34. + local_p.z * 13. + TIME * 1.6);
  vec3 heat = mix(vec3(1.,.092,.014),vec3(1.,.45,.047),clamp(tint.g * breakup * 2.13,0.,.78));
  float ash = max(0., sin(local_p.z*87. + local_p.x*61. + sin(local_p.y*26.)*1.31) * sin(local_p.y*53. + local_p.z*51.));
  float hot = smoothstep(.14,.66,ash) * .67 + .13;
  ALBEDO = mix(heat*.55*breakup,vec3(.059,.025,.018),coal);
  EMISSION = mix(heat * (.90 + .14 * fire) * breakup,vec3(.82,.124,.012)*hot*(.8+.20*fire),coal);
 } else {
  EMISSION = tint * light * (1.75 + .18 * fire) + tint * (.10 + .095 * warm);
 }
}
