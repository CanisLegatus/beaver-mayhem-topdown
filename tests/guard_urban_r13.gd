extends SceneTree
# Integrated production guard scene, actual near/distant architecture,
# exact prior pane schedule, real footprint and materials. No GPU claim.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Lights=preload("res://scripts/jobs/guard_neighborhood_lights.gd")
var total:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(v:bool,msg:String)->void:
 total+=1
 if not v:failed+=1;printerr("FAIL URBAN R13: ",msg)
func _test()->void:
 root.size=Vector2i(1280,720)
 var t:=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t)
 t.setup(Watch.create_shift(4,77),func(_action):pass,false)
 for i in 5:await physics_frame
 t.set_process(false)
 var viewport_before:Vector2i=t.viewport.size
 var y=t.yard
 var expected:=[Vector3(-.60,0,-28.30),Vector3(10.3,0,-34.2)]
 var scales:=[Vector3.ONE*.84,Vector3(.68,1.08,.72)]
 ck(y.residential_blocks.size()==2,"two actual separate R13 apartment assets")
 var surface_count:=0;var glass_count:=0
 for i in 2:
  var house:Node3D=y.residential_blocks[i]
  ck(house.position.is_equal_approx(expected[i]) and house.scale.is_equal_approx(scales[i]),"existing near building transform preserved")
  var names:Array[String]=[]
  var front_vertices:=PackedVector3Array()
  var first:=true;var bounds:AABB
  for mesh:MeshInstance3D in house.find_children("*","MeshInstance3D",true,false):
   if mesh.mesh==null:continue
   var b:=mesh.global_transform*mesh.get_aabb()
   bounds=b if first else bounds.merge(b);first=false
   names.append(String(mesh.name))
   for j in mesh.mesh.get_surface_count():
    var m:=mesh.get_active_material(j) as StandardMaterial3D
    if not m:continue
    if m.albedo_texture!=null and m.albedo_texture.resource_path.contains("/guard/r13/"):
     surface_count+=1
     ck(m.normal_enabled and m.normal_texture!=null and m.roughness_texture!=null,"real architectural PBR material")
    if m.resource_name.to_lower().contains("urban blue-grey glazing"):
     glass_count+=1
     ck(m.albedo_color.b>m.albedo_color.r and not m.emission_enabled,"unlit daylight glass actually cool, no emission")
     var verts:PackedVector3Array=mesh.mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]
     for v:Vector3 in verts:
      var local:=house.to_local(mesh.to_global(v))
      if absf(local.z-2.142)<.008:front_vertices.append(local)
  ck(not first and bounds.end.z<y.ROAD_NORTH_EDGE-.75,"full actual near geometry including balcony/roof clears north asphalt+sidewalk")
  ck(names.size()>=10,"multiple real near architecture surfaces")
  var panes:=house.get_node("OccupiedWindowPanes") as MultiMeshInstance3D
  ck(panes!=null and panes.multimesh.instance_count==36,"exact previous near pane count")
  var sockets:PackedVector3Array=panes.get_meta("pane_centers")
  ck(sockets.size()==36,"36 authored aperture sockets supplied to actual MultiMesh")
  for row in 4:
   for col in 9:
    var center:=Vector3((col-4)*1.48-.04,1.21+row*1.76,2.1555)
    ck(sockets[row*9+col].is_equal_approx(center),"original facade glass socket "+str(row)+" "+str(col))
    if DisplayServer.get_name()!="headless":
     ck(panes.multimesh.get_instance_transform(row*9+col).origin.is_equal_approx(center),"real renderer aperture instance transform")
    # Inspect actual front-facing GLB glass four corners below every
    # scheduled overlay. This is stronger than dummy MultiMesh readback.
    var corners:=0
    for side_x:int in [-1,1]:
     for side_y:int in [-1,1]:
      var corner:=Vector3(center.x+float(side_x)*.821*.5,center.y+float(side_y)*1.07*.5,2.142)
      var found:=false
      for v:Vector3 in front_vertices:
       if v.distance_to(corner)<.007:found=true;break
      if found:corners+=1
    ck(corners==4,"actual front glazing geometry aligned "+str(row)+" "+str(col))
 var site=t.head_look.walk.site
 ck(site.district.scene_file_path.ends_with("keeper-neighborhood-r13.glb"),"actual expanded district geometry loaded")
 ck(site.window_lights.materials.size()>=5 and site.window_lights.windows.size()>60,"distant connected glazing schedule preserved")
 for m:ShaderMaterial in site.window_lights.materials:
  var base:Color=m.get_shader_parameter("glass_color")
  ck(base.b>base.r and base.g>base.r,"cool daytime base, not amber painted pane")
 var programs:Array[Color]=y.residential_windows.windows
 var totals:Array[int]=[]
 for minutes:float in [0.,145.,280.,345.,460.,650.]:
  var count:=0
  for w:Color in programs:
   if Lights.is_occupied(w,minutes):count+=1
  totals.append(count)
 ck(programs.size()==72 and totals==[0,57,34,20,0,0],"original independent evening window schedule exact")
 var wakeups:=0
 for p:Color in programs+site.window_lights.windows:
  if p.a<.972:continue
  var waking:=335.+145.*p.b
  if not Lights.is_occupied(p,waking-3.) and Lights.is_occupied(p,waking+5.) and not Lights.is_occupied(p,waking+17.):wakeups+=1
 ck(wakeups>0,"rare overnight relights preserved")
 ck(surface_count>=10 and glass_count>=2,"near new mapped architecture and cool glass physically mounted")
 ck(t.viewport.size==viewport_before,"native viewport policy unchanged")
 print("URBAN R13 pane counts ",totals," near materials=",surface_count," cool glass surfaces=",glass_count," district programs=",site.window_lights.windows.size()," relights=",wakeups)
 print("URBAN R13 ",total-failed,"/",total," headless=",DisplayServer.get_name()=="headless")
 quit(0 if failed==0 else 1)
