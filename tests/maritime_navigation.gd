extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
const V=preload("res://scripts/jobs/maritime/voyage.gd")
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:printerr("FAIL ",msg);failed+=1
func _test()->void:
 var l:=Lab.new();root.add_child(l);l.begin(null,null)
 l.set_physics_process(false)
 await process_frame
 check(l.ready_play and l.ship.triangles>5000 and l.ship.hull_mesh.mesh.get_surface_count()<35,"actual authored trawler mesh active and material-batched")
 check(l.camera.get_parent()==l.ship and l.camera.current,"player camera is aboard moving hull")
 var old:Vector3=l.walker
 for i in 200:l.walk_local(Vector2(0,-1),1./60.)
 l._render()
 check(l.walker.z<-2.9 and absf(l.walker.x+.06)<.001 and old.z>2.,"person physically traverses deck/door/wheelhouse")
 var y:float=l.walker.z
 for i in 90:l.walk_local(Vector2(-1,0),1./60.)
 check(l.walker.x> -1.37 and l.walker.z==y,"port bulkhead blocks lateral walking")
 l.walker=Vector3(.28,0.,-2.40);l.yaw=0.;l.pitch=-.72;l._render()
 check(l._focus()=="helm","aim and use physical helm from wheelhouse")
 l.perform_action()
 check(l.helm and l.voyage.docked and l.action.text=="Отдать швартовы","boarding helm does not silently unmoor")
 l.perform_action()
 check(l.helm and not l.voyage.docked and not l.mooring.visible,"explicit unmoor does not immediately offer mooring")
 var v=l.voyage
 l._throttle(.75)
 var start_fuel:float=v.fuel
 for i in 900:v.advance(1./60.)
 check(v.p.y>60. and v.p.y<130. and v.fuel<start_fuel and v.speed>3.,"actual speed/control advances EN and consumes fuel")
 var on:=Bed.depth_at(Vector2.ZERO);var shallow:=Bed.depth_at(Vector2(138,80));var shel:=Bed.depth_at(Vector2(-550,950));var deep:=Bed.depth_at(Vector2(100,2110))
 check(on>5. and shallow<5. and shel>30. and deep>190.,"field has harbor channel, shallow bank, shelf and deep basin")
 var canyon:=Bed.depth_at(Vector2(202,820))-Bed.depth_at(Vector2(400,820))
 check(canyon>15.,"actual depression in shelf edge")
 var trace:=Bed.sonar_transect(Vector2(202,820),Vector2.RIGHT)
 check(trace.size()==33 and absf(trace[16]-Bed.depth_at(Vector2(202,820)))<.00001,"sonar center sample is real bathymetric depth")
 var tile=l.bed.tiles[Vector2i.ZERO]
 var mesh:Array=tile.mesh.surface_get_arrays(0)
 for idx in [0,37,110,220]:
  var pos:Vector3=mesh[Mesh.ARRAY_VERTEX][idx]
  check(is_equal_approx(pos.y,-Bed.depth_at(Vector2(pos.x,-pos.z))),"same data in actual seabed mesh vertex")
 var positive:=false
 var grounding:=false
 for n in range(50,150,4):
  var d:=Bed.depth_at(Vector2(138,n))
  positive=positive or d>.03
  grounding=grounding or d<=V.DRAFT-.1
 check(positive and grounding,"navigable water passes into real shallow shoal below draft")
 v.heading=0.;v.p=Vector2(138,53);v.speed=3.;v.throttle=.6
 for i in 430:v.advance(1./60.)
 print("GROUND ",v.p,v.hull,v.clearance_at(v.p),v.incident)
 check(v.hull<100. and v.incident.begins_with("Мель"),"grounding damages hull from actual draft minus bathymetry")
 v.throttle=0.;v.speed=0.;v.p=Vector2(-67,250)
 check(v.set_pot() and v.pots[0].position.distance_to(v.p)<1e-6 and not v.start_haul(),"crab buoy stores real EN, cannot pull immediately")
 for i in 331:v.advance(.09)
 v.p=v.pots[0].position
 check(v.start_haul(),"retrieval requires position and completed soak")
 l._render()
 check(l.ship.lift_pot.visible and l.ship.rope.visible and l.ship.lift_pot.position.y<0.,"real rope and physical submerged pot appear on haul")
 for i in 29:v.advance(.085)
 l._render()
 check(l.ship.lift_pot.position.y>0. and l.ship.drum.rotation.x>0.,"winch animates the whole loaded pot to deck")
 for i in 20:v.advance(.085)
 l._render()
 check(l.ship.catch_models[&"crab"].visible and l.ship.catch_models[&"haddock"].visible and not l.ship.lift_pot.visible,"real catch geometry appears in physical sorting tubs")
 check(v.pots.is_empty() and v.pending.has(&"crab"),"winch completes a staging catch")
 check(v.sort_catch(&"crab",true) and v.sort_catch(&"haddock",false) and v.cargo.has(&"crab"),"physically sorted catch only in storage")
 v.p=Vector2(0.,8.);v.speed=0.
 var r:Dictionary=v.moor()
 check(r.catch_kg>0. and r.earnings>0 and v.moor().is_empty(),"final berth sale result emitted once per actual landing")
 l.audio.stop_all();await create_timer(.14).timeout
 l.queue_free();await process_frame
 print("MARITIME_NAVIGATION ",checks-failed,"/",checks," depth: ",on," / ",shallow," / ",shel," / ",deep," canyon ",canyon)
 quit(int(failed>0))
