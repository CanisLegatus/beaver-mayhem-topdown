extends MeshInstance3D
## Reuse the vessel shader when mounted in the combined preview. A small
## simple fallback is retained only for an isolated proof without maritime.
const Legacy=preload("res://assets/jobs/port_hub/pier-preview-water.gdshader")
const SeaPath="res://scripts/jobs/maritime/ocean.gdshader"
static var cached_mesh:ArrayMesh
var state_mat:ShaderMaterial
var flow_clock:=0.0
var ready_shore:=false
func setup(sun_dir:Vector3,fog:Color=Color("#92a9ad"))->void:
 var has_sea:=ResourceLoader.exists(SeaPath)
 if not is_instance_valid(cached_mesh):cached_mesh=_grid()
 mesh=cached_mesh;cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 extra_cull_margin=6.
 state_mat=ShaderMaterial.new()
 state_mat.shader=load(SeaPath) if has_sea else Legacy
 material_override=state_mat
 if has_sea:
  state_mat.set_shader_parameter("en_origin",Vector2.ZERO)
  state_mat.set_shader_parameter("sun_direction",sun_dir)
  state_mat.set_shader_parameter("state",.20)
  state_mat.set_shader_parameter("fog_color",fog)
  state_mat.set_shader_parameter("fog_density",.0065)
 ready_shore=has_sea
func _process(dt:float)->void:
 if not ready_shore or not is_visible_in_tree():return
 flow_clock+=dt
 state_mat.set_shader_parameter("water_time",fmod(flow_clock,100000.))
static func _grid()->ArrayMesh:
 const N:=81
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var points:=PackedVector3Array()
 for z in N:
  for x in N:
   var a:=2.*x/(N-1)-1.;var b:=2.*z/(N-1)-1.
   points.append(Vector3(signf(a)*pow(absf(a),2.02)*280.,0.,signf(b)*pow(absf(b),2.02)*(380. if b<0. else 35.)))
 for z in range(N-1):
  for x in range(N-1):
   var i:=z*N+x
   for k:int in [i,i+1,i+N+1,i,i+N+1,i+N]:st.add_vertex(points[k])
 st.generate_normals();st.index();return st.commit()
func weather(sea_state:float,mist:float,direction:Vector3)->void:
 if not ready_shore:return
 state_mat.set_shader_parameter("state",clampf(sea_state,0.,1.))
 state_mat.set_shader_parameter("fog_density",clampf(mist,.002,.035))
 state_mat.set_shader_parameter("sun_direction",direction)
