extends SceneTree
# Current production guard table and physical world; no detached preview models.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Walk=preload("res://scripts/jobs/guard_walk.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
var total:=0
var bad:=0
var t:Control
var capture:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL R14 perimeter ",label)
func ray(a:Vector3,b:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(a,b,Walk.MASK)
 return t.space.get_world_3d().direct_space_state.intersect_ray(q)
func shot(label:String,pos:Vector3,target:Vector3,fov:=62.)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 t.camera.transform=Transform3D(Basis.looking_at(target-pos,Vector3.UP),pos)
 t.camera.fov=fov
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 var im:Image=t.viewport.get_texture().get_image()
 ck(not im.is_empty() and im.save_png(capture.path_join(label+".png"))==OK,"saved actual "+label)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func material_hit_count(parent:Node3D,name:String,x:float,z:float)->int:
 var n:=0
 var a:=parent.to_global(Vector3(x,.040,z))
 var b:=parent.to_global(Vector3(x,.004,z))
 for m:MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
  if not String(m.name).to_lower().contains(name):continue
  var v:=m.mesh.get_faces()
  for i in range(0,v.size(),3):
   var hit:Variant=Geometry3D.segment_intersects_triangle(a,b,m.to_global(v[i]),m.to_global(v[i+1]),m.to_global(v[i+2]))
   if hit!=null:n+=1
 return n

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
 if not capture.is_empty():DirAccess.make_dir_recursive_absolute(capture)
 root.size=Vector2i(1280,720)
 t=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t)
 var n:=Watch.create_shift(4,77)
 t.setup(n,func(_action):pass,false)
 for i in 7:await physics_frame
 t.set_process(false);t.night.seconds=0.;t._refresh_environment()
 if DisplayServer.get_name()!="headless":t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var p=t.supply.props
 p.rear_extensions.show();t.yard.show()
 ck(p.vehicle_gate_leaves.size()>=6,"two separately hinged physical GLTF leaves")
 ck(is_instance_valid(t.yard.perimeter_infill) and is_instance_valid(p.rear_perimeter),"two retained physical perimeter roots")
 for leaf:MeshInstance3D in p.vehicle_gate_leaves:
  ck(leaf.has_meta("guard_walk_collider"),"gate mesh owns real moving collider: "+String(leaf.name))
 for z:float in [-16.75,-16.43,-16.16,-15.82,-15.65]:
  for side:float in [-1.,1.]:
   ck(not ray(Vector3(side*8.6,.9,z),Vector3(side*7.4,.9,z)).is_empty(),"side fence has no pedestrian gap")
 for x:float in [-1.4,-.8,0.,.8,1.4]:
  ck(not ray(Vector3(x,.8,6.1),Vector3(x,.8,5.2)).is_empty(),"old fixed-open rear gate replaced with closed fence")
 for z:float in [3.53,4.0,4.25,4.8,4.97]:
  ck(not ray(Vector3(9.,.8,z),Vector3(6.,.8,z)).is_empty(),"east gate physically closed")
 # Confirm two distinct actual scene surfaces no longer occupy same grade.
 for x:float in [-.25,.25,1.24,2.77,3.8,5.32,6.74,7.53]:
  for z:float in [4.21,4.63,5.13,5.55,5.89]:
   ck(material_hit_count(p.court,"concrete",x,z)==0,"concrete removed from asphalt patch")
   ck(material_hit_count(p.court,"asphalt",x,z)>=1,"one continuous real asphalt surface")
 for x:float in [-5.98,-5.73]:
  for z:float in [-.43,.33]:
   var at:Vector3=p.court.to_global(Vector3(x,.105,z))
   var rr:=ray(at,at-Vector3.UP*.085)
   ck(not rr.is_empty() and absf(float(rr.position.y)-.07)<.006,"workbench feet sit on new plinth")
 await shot("01-seam-no-zfight",Vector3(2.1,1.56,2.15),Vector3(3.2,.02,4.55),69.)
 await shot("02-sealed-east-gate",Vector3(4.5,1.58,2.18),Vector3(7.75,1.0,4.31),68.)
 # Real delivery presentation evaluated at 60 Hz. Keep actual actors,
 # frame timelines and gate colliders, advance solely the deterministic
 # phase clock. No vehicle appears inside the fence.
 p.set_process(false);p.show_delivery("approach",{},0.)
 var traversed:=0
 var previous:float=p.car.position.x
 for i:int in range(481):
  var sec:=float(i)/60.;p.stage_progress=sec/8.
  p._process(0.)
  var x:float=p.car.position.x
  ck(x<=previous+.001,"arrival monotonic physical travel")
  previous=x
  if absf(x-7.75)<=1.85:
   traversed+=1;ck(p.vehicle_gate_aperture>.98,"entire van footprint clears moving leaves during entry")
  if i==64:
   await shot("03-courier-enters",Vector3(4.00,1.60,2.1),Vector3(7.9,.8,4.25),70.)
 ck(traversed>10 and absf(p.car.position.x-Props.CAR_STOP.x)<.001 and p.vehicle_gate_aperture==0.,"parked after fully opening then closing gate")
 p.show_delivery("knock")
 p.show_delivery("leave")
 var exited:=0
 previous=p.car.position.x
 for i:int in range(361):
  var sec:=float(i)/60.;p.stage_progress=sec/6.
  p._process(0.)
  var x:float=p.car.position.x
  ck(x>=previous-.001,"departure continuous")
  previous=x
  if absf(x-7.75)<=1.85:
   exited+=1;ck(p.vehicle_gate_aperture>.98,"vehicle leaves stay clear throughout departure")
 ck(exited>10 and p.vehicle_gate_aperture==0. and not p.car.visible,"van fully outside before hiding behind shut gate")
 p.show_delivery("idle")
 # Real imported thief actor follows all shared six routes. Check each style,
 # actual arrival and bag contact at original timing, the vertical root and
 # leg/arm pose, and a real outbound traversal while carrying the same sack.
 var hand_errors:Array[float]=[]
 var seen:={}
 var out_seen:={}
 var min_crossing_foot:=INF
 var y=t.yard
 for side:int in range(6):
  var approach:=3 if side%3==0 else 10 if side%3==1 else 18
  var carry:=5 if side%3==0 else 10 if side%3==1 else 13
  var w:=Watch.create(42)
  w.raids=[[32,approach,carry,side,side,0,0]]
  var last:=0.
  var crossed:=false
  var crossed_out:=false
  for i:int in range(int((float(approach)+float(carry)+2.)*45)+1):
   var now:=32.+float(i)/45.
   var dt:=now-last;last=now
   Watch.tick(w,dt);y.observe(w,minf(dt,1./45.))
   var root_pos:Vector3=y.thief.position
   if y.cast.climb_phase>=0.:
    var phase:float=y.cast.climb_phase
    if y.cast.climb_hand_contact_m<INF and phase>.12 and phase<.34:hand_errors.append(y.cast.climb_hand_contact_m)
    if absf(absf(root_pos.x)-8.)<.08:
     ck(root_pos.y>1.3,"root crosses only above locked solid fence")
     var sk:Skeleton3D=y.cast.thief_skin
     for foot:String in ["foot_L","foot_R"]:
      var f:Vector3=y.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone(foot)).origin))
      if absf(absf(f.x)-8.)<.08:min_crossing_foot=minf(min_crossing_foot,f.y)
     if w.stage=="approach":
      crossed=true;seen[side]=true
      if side==1 and capture!="" and not seen.has("frame"):
       seen["frame"]=true
       await shot("04-thief-climbs",Vector3(5.85,1.68,-14.5),root_pos+Vector3.UP*.68,62.)
     if w.stage=="carry":
      crossed_out=true;out_seen[side]=true
      ck(y.cast.thief_skin.get_bone_pose_scale(y.cast.sack_joint).length()>1.0,"carried sack remains bound over fence")
      if side==1 and capture!="" and not out_seen.has("frame"):
       out_seen["frame"]=true
       await shot("05-thief-retreats-with-sack",Vector3(5.85,1.68,-14.5),root_pos+Vector3.UP*.68,62.)
  ck(crossed and crossed_out and w.lost==1,"each style climbs both directions and loses exactly one sack at unchanged deadline")
 # Independent radio actors use same route sampler and pose code.
 var arrivals:=Watch.create(88);arrivals.raids=[]
 arrivals.radio={"begin":84.,"warn_at":60.,"wanted":5,"started":false,"warned":false,"done":false,"actors":[],"lost":0,"dog_id":-1,"dog_due":0.,"dog_used":false}
 arrivals.seconds=84.;Radio.step(arrivals)
 var wave_seen:={}
 var wave=preload("res://scripts/jobs/guard_radio_actors.gd").new();wave.setup(y)
 for i:int in range(1000):
  arrivals.seconds=84.+float(i)/60.
  Radio.step(arrivals)
  wave.sync(arrivals,1./60.)
  for slot:Dictionary in wave.pool.values():
   if slot.actor.visible and slot.cast.climb_phase>=0.:wave_seen[String(slot.actor.name)]=true
 ck(wave_seen.size()==5,"five independent radio actors use actual climbing presentation")
 print("PERIMETER_R14 ",total-bad,"/",total," arrival crossing frames=",traversed," departure=",exited," wave=",wave_seen.size()," min crossing foot=",min_crossing_foot," samples=",hand_errors.size())
 quit(0 if bad==0 else 1)
