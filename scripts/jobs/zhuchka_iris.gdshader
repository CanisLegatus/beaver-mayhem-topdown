shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_burley;
uniform vec3 warm_dark_brown:source_color=vec3(.39,.219,.119);
uniform vec3 soft_brown_limbus:source_color=vec3(.15,.077,.045);
void fragment(){
 // UV.y in Godot glTF is flipped by the glTF import only if required by the mesh pipeline.
 float r=UV.y;
 float phi=UV.x*TAU;
 float limbus=smoothstep(.818,.960,r);
 float striae=(sin(phi*43.+r*23.)+sin(phi*97.+r*31.))*.038;
 float inner=(1.-smoothstep(.59,.68,r))*.08;
 ALBEDO=mix(warm_dark_brown,soft_brown_limbus,limbus)*(1.+striae-inner);
 ROUGHNESS=.72;
}
