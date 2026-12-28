extends SceneTree
# Loaded actual guard scene, not authored concept or disconnected renderer.
# Native capture mode uses fixed diagnostic cameras only. Collision tests
# exercise world physics on all traversed actor/vehicle path segments.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Walk=preload("res://scripts/jobs/guard_walk.gd")
var total:=0
var failed:=0
var t:Control
var capture:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 total+=1
 if not ok:failed+=1;printerr("FAIL YARD R11: ",label)
func ray(a:Vector3,b:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(a,b,Walk.MASK)
 return t.space.get_world_3d().direct_space_state.intersect_ray(q)
func corridor(points:PackedVector3Array,radius:float,ys:Array,label:String)->void:
 for i in range(1,points.size()):
  var a:=points[i-1]
  var b:=points[i]
  var dir:=Vector3(b.x-a.x,0,b.z-a.z)
  if dir.length_squared()<.00001:continue
  var side:=dir.normalized().cross(Vector3.UP)*radius
  for y in ys:
   for j in [-1,0,1]:
    var aa:Vector3=Vector3(a.x,y,a.z)+side*j
    var bb:Vector3=Vector3(b.x,y,b.z)+side*j
    var r:=ray(aa,bb)
    ck(r.is_empty(),label+" segment "+str(i)+" height "+str(y)+" offset "+str(j)+(" obstacle "+str(r.get("position")) if not r.is_empty() else ""))
func support(p:Vector3,label:String)->void:
 var r:=ray(p+Vector3.UP*.40,p+Vector3.DOWN*.50)
 ck(not r.is_empty(),label+" floor present")
 if not r.is_empty():ck(float(r.position.y)>=-.08 and float(r.position.y)<=.12,label+" continuous ground grade "+str(r.position.y))
func shot(label:String,pos:Vector3,target:Vector3,fov:=62.)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 t.camera.transform=Transform3D(Basis.looking_at(target-pos,Vector3.UP if absf((target-pos).normalized().dot(Vector3.UP))<.985 else Vector3.FORWARD),pos)
 t.camera.fov=fov
 for i in 4:
  await process_frame;await RenderingServer.frame_post_draw
 var im:Image=t.viewport.get_texture().get_image()
 ck(not im.is_empty() and im.save_png(capture.path_join(label+".png"))==OK,"saved actual "+label)
 print("YARD DRAW ",label," ",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives ",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 if not capture.is_empty():DirAccess.make_dir_recursive_absolute(capture)
 root.size=Vector2i(1280,720)
 t=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t)
 t.setup(Watch.create_shift(4,77),func(_action):pass,false)
 for i in 6:await physics_frame
 t.set_process(false)
 var w=t.head_look.walk
 var props=t.supply.props
 props.rear_extensions.show()
 w.site.district.show()
 ck(w.collider_count>12 and w.gate.get_child_count()>0,"real authored gate and collision preloaded")
 ck(absf(w.GATE_PIVOT.x-5.76)<.002,"reference-sized physical hinge")
 t.yard.set_yard_wetness(0.)
 ck(t.yard.wet_surfaces.size()>=2,"actual PBR hardstanding material binding")
 t.yard.set_yard_wetness(1.)
 for row:Dictionary in t.yard.wet_surfaces:
  ck(row.material.roughness<row.rough and row.material.albedo_color.r<row.color.r,"actual wet pavement response")
 t.yard.set_yard_wetness(0.)
 # Gate opens around the same hinge; physical leaf moves out of corridor.
 w.gate.rotation.y=1.48
 props.door.rotation.y=-1.63
 for i in 4:await physics_frame
 var footpath:=PackedVector3Array([Vector3(5.04,0,-19.63),Vector3(5.04,0,-17.24),Vector3(2.42,0,-15.35),Vector3(2.00,0,-12.40),Vector3(1.95,0,-8.5),Vector3(3.35,0,-6.75),Vector3(3.35,0,-4.80),Vector3(3.35,0,-1.22),Vector3(3.35,0,.25),Vector3(.10,0,.25),Vector3(.10,0,-.48)])
 corridor(footpath,.17,[.30,.72,1.30],"entry/exit footpath")
 for i in range(1,footpath.size()):
  for f in [0.,.33,.67,1.]:support(footpath[i-1].lerp(footpath[i],f),"entry/exit floor")
 # During the live shift the staff gate is latched. Spawning does not
 # run in the pre-checkin/checked-out interval with the gate swinging.
 w.gate.rotation.y=0.
 for i in 4:await physics_frame
 # Six bag positions exactly on the same marked collection bed.
 ck(t.yard.bags.size()==6,"six real sacks unchanged")
 for j in 6:
  var sack:Vector3=t.yard.sack_spots[j]
  var floor_ray:=ray(sack+Vector3.UP*.25,sack+Vector3.DOWN*.20)
  ck(not floor_ray.is_empty() and absf(float(floor_ray.position.y)-sack.y)<.015,"bag "+str(j)+" rests on authored pad")
  var target:=sack+Vector3.UP*.39
  var eye:Vector3=t.window_transform.origin
  var face:=eye.lerp(target,(-4.49-eye.z)/(target.z-eye.z))
  ck(ray(face,target).is_empty(),"bag "+str(j)+" has clear exterior sightline through window")
  for index in 6:
   var entry:Vector3=t.yard.visitor_entrance(index)
   var exit:Vector3=t.yard.visitor_exit(index)
   corridor(PackedVector3Array([exit,t.yard.visitor_escape(exit,1.)]),.20,[.31,.80],"thief exterior escape")
   var facing:float=t.yard._sack_yaw(j)
   var toward:Vector3=sack+Basis(Vector3.UP,facing)*(t.yard.cast.ground_sack_grip_local()-t.yard.cast.pickup_grasp_local())
   toward.y=t.yard.HEAP_FLOOR
   var alignment:float=t.yard.PICKUP_ALIGNMENT if j<3 else -t.yard.PICKUP_ALIGNMENT
   for bend in [-.35,.15]:
    for gate_pos:Vector3 in [entry,exit]:
     var points:PackedVector3Array=t.yard._approach_points(gate_pos,toward,bend,alignment)
     corridor(points.slice(0,t.yard.CLIMB_FIRST+1),.20,[.31,.80],"thief outside path")
     corridor(points.slice(t.yard.CLIMB_LAST),.20,[.31,.80],"thief inside path")
     var sign_:=signf(gate_pos.x)
     var lane:float=points[t.yard.CLIMB_FIRST].z
     ck(not ray(Vector3(8.5*sign_,.8,lane),Vector3(7.5*sign_,.8,lane)).is_empty(),"thief can no longer walk through fence")
     var clear_crossing:=false
     for segment:int in range(t.yard.CLIMB_FIRST+1,t.yard.CLIMB_LAST+1):
      var u:Vector3=points[segment-1];var v:Vector3=points[segment]
      if (absf(u.x)-8.)*(absf(v.x)-8.)<=0.:
       var crossing:=u.lerp(v,(8.*sign_-u.x)/(v.x-u.x))
       clear_crossing=crossing.y>1.3
     ck(clear_crossing,"physical climbing path raises root over solid fence")
 var dog:=PackedVector3Array(preload("res://scripts/jobs/guard_chase_cast.gd").BOOTH_DOG_ROUTE)
 # Indoor segment includes dog-only threshold flap; external segments
 # are independent of any moving doorway and must be unobstructed.
 var exterior_dog:=PackedVector3Array()
 for i in range(2,dog.size()):exterior_dog.append(dog[i])
 corridor(exterior_dog,.13,[.22,.42],"Zhuchka exterior route")
 # Actual van footprint and body in delivery corridor, not an arbitrary
 # empty region. Deactivate dynamic van/courier bodies while measuring.
 props.car.hide();props.courier.hide()
 w.vehicle_collider.disabled=true;w.courier_collider.disabled=true
 props.set_vehicle_gate_aperture(1.)
 for i in 3:await physics_frame
 for z in [Props.CAR_STOP.z-.72,Props.CAR_STOP.z,Props.CAR_STOP.z+.72]:
  for y in [.27,.63,1.15]:
   ck(ray(Vector3(Props.CAR_STOP.x-1.6,y,z),Vector3(Props.CAR_ENTRY.x+1.6,y,z)).is_empty(),"courier vehicle sweep")
 corridor(PackedVector3Array([Props.CAR_EXIT,Props.MARK,Props.PRESENT_MARK]),.19,[.27,.72,1.20],"courier foot approach")
 props.set_vehicle_gate_aperture(0.)
 for i in 3:await physics_frame
 ck(not ray(Vector3(9.,.8,Props.CAR_STOP.z),Vector3(6.,.8,Props.CAR_STOP.z)).is_empty(),"actual closed vehicle gate blocks road")
 ck(not ray(Vector3(0.,.8,6.1),Vector3(0.,.8,5.2)).is_empty(),"old rear gap sealed")
 # Live engine frame fixtures show station zoning and real first-person
 # viewpoints without pretending to be uninterrupted walking gameplay.
 t.night.seconds=0.;t._refresh_environment();t.yard.show()
 props.court.show();props.court_detail_model.show();props.rear_extensions.show()
 await shot("01-yard-plan",Vector3(0,27,-7),Vector3(0,0,-7),59.)
 await shot("02-front-entrance",Vector3(5.04,1.56,-17.24),Vector3(-.25,.78,-8.40),74.)
 await shot("03-bag-view",t.window_transform.origin,t.window_transform.origin-t.window_transform.basis.z*10.,63.)
 await shot("04-rear-delivery-apron",Vector3(.21,1.56,-.39),Vector3(2.75,.65,4.0),75.)
 await shot("05-west-workspace",Vector3(-1.85,1.56,.54),Vector3(-5.65,.85,1.99),68.)
 t.night.seconds=Watch.DURATION*.5;t._refresh_environment()
 t.yard.set_yard_wetness(.96) # controlled rainy pavement fixture, same actual material
 await shot("06-front-night",Vector3(2.02,1.56,-7.10),Vector3(.05,.70,-13.6),69.)
 t.set_guard_power_available(false)
 await shot("07-front-blackout",Vector3(2.02,1.56,-7.10),Vector3(.05,.70,-13.6),69.)
 print("YARD R11 ",total-failed,"/",total," headless=",DisplayServer.get_name()=="headless"," colliders=",w.collider_count)
 quit(0 if failed==0 else 1)
