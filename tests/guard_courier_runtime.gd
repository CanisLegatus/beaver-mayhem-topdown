extends "res://tests/guard_free_look.gd"
## Real lab gameplay via title buttons, touch gestures and full phone order;
## clock and courier state advance using normal delivery flow.
var props
var phase:=""
var arrivals:Dictionary={}
var steps:=0
var peak_primitives:=0
var native_scale:=false
var knock_samples:=0
var center_knock_error:=0.0
var skin_triangles:=0
var time_begin:=0
var closed_bag_clearance:=INF
var peek_separation:=INF
var peek_samples:=0
var max_order:=false
var sparse:=false
var claim:=false
var take:=false
var recording:=false
var film_frame:=0
const FULL:={"water":1,"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3}

func until(p:String,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
 while table.night.get("delivery",{}).get("phase","idle")!=p and Time.get_ticks_msec()<deadline:
  await process_frame
 return table.night.get("delivery",{}).get("phase","idle")==p

func monitor()->void:
 var p:String=table.night.get("delivery",{}).get("phase","idle")
 if p!=phase:
  arrivals[p]=float(table.night.seconds)
  if take and p=="approach":
   table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
   recording=true
  if take and p=="idle" and recording:
   recording=false
   table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  print("COUR_PHASE ",p," t=",table.night.seconds," wall=",Time.get_ticks_msec()-time_begin)
  phase=p
 if DisplayServer.get_name()!="headless":
  peak_primitives=maxi(peak_primitives,table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
 if not is_instance_valid(props):return
 if not props.courier.visible:return
 if p=="approach":
  steps=maxi(steps,props.last_step+1)
 if flow.mode=="peek" and p in ["approach","knock"]:
  peek_samples+=1
  peek_separation=minf(peek_separation,props.courier.position.z-.320-table.camera.position.z)
 if p=="knock" and not props.door_peek and absf(props.door.rotation.y)<.13:
  for x:float in [-.435,.435]:
   for z:float in [-.296,.296]:
    var corner:Vector3=props.to_local(props.bag.to_global(Vector3(x,0.,z)))
    closed_bag_clearance=minf(closed_bag_clearance,corner.z-(props.DOOR_AT.z+.042))
  var t:=fposmod(props.clock-props.phase_start,4.35)
  var plate:Vector3=props.knock_surface_world()
  for beat in [.24,.49,.75]:
   if absf(t-beat)<.024:
    knock_samples+=1
    center_knock_error=maxf(center_knock_error,props.courier_motion.knock_point.distance_to(plate))

func frame(name:String)->void:
 # Sparse native verification suppresses the software renderer only between
 # proof frames. Actual production camera, gameplay and clock drive the samples.
 if sparse and not recording and DisplayServer.get_name()!="headless":
  table.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
  await process_frame
 await super.frame(name)

func record_native()->void:
 if not recording:return
 var image:=root.get_texture().get_image()
 if not image.is_empty():
  image.save_jpg(pictures.path_join("frames/%05d.jpg"%film_frame),.91)
  film_frame+=1

func item_bounds(unit:Node3D)->AABB:
 var bounds:=AABB()
 var first:=true
 for mesh:MeshInstance3D in unit.find_children("*","MeshInstance3D",true,false):
  var row:Transform3D=props.bag_items.global_transform.affine_inverse()*mesh.global_transform
  var box:AABB=row*mesh.get_aabb()
  bounds=box if first else bounds.merge(box);first=false
 return bounds

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="brief":brief=true
  elif a=="full":max_order=true
  elif a=="sparse":sparse=true
  elif a=="claim":max_order=true;claim=true
  elif a=="take":take=true;sparse=true
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g)
 await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 check(not table.has_meta("guard_warming"),"native readied outfit with guard prewarm")
 head=table.head_look;flow=table.supply;props=flow.props
 if sparse and DisplayServer.get_name()!="headless":table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 check(is_instance_valid(props.courier_rig) and props.courier_rig.get_bone_count()==18,"18-bone imported runtime skin")
 check(props.courier_skin.find_children("*","MeshInstance3D",true,false).size()==1,"single material-batched model")
 var skin:MeshInstance3D=props.courier_skin.find_children("*","MeshInstance3D",true,false)[0]
 check(skin.skin!=null and skin.skin.get_bind_count()==18,"18 actual skin weights bind in Godot")
 var surfaces:=skin.mesh.get_surface_count()
 check(surfaces<=20,"at most twenty model surfaces")
 for i in surfaces:
  skin_triangles+=int(skin.mesh.surface_get_array_index_len(i)/3.0)
 check(skin_triangles<82000 and skin_triangles>=36000,"Sculta silhouette remains but no duplicate studio bag/groom")
 if take:
  check(not pictures.is_empty() and DirAccess.make_dir_recursive_absolute(pictures.path_join("frames"))==OK,"native continuous film destination")
  RenderingServer.frame_post_draw.connect(record_native)
 var original_viewport:Vector2i=table.viewport.size
 # Fixture establishes stock and spending money, not route, movement, or camera.
 lab.screen.test_guard_wallet=500
 flow.stock.tea=0
 if max_order:
  flow.stock.water_ml=0
  for k:String in ["coffee","food","ammo","battery"]:flow.stock[k]=0
  var rng:=RandomNumberGenerator.new()
  for serial in 100:
   rng.seed=hash(["guard/supply/v1",table.night.seed,serial+1])
   if (rng.randi_range(0,99)<23)==claim:
    flow.stock.serial=serial;break
 flow.sync()
 time_begin=Time.get_ticks_msec()
 process_frame.connect(monitor)
 await focus("phone");await button(head.primary);await wait(.82)
 check(flow.mode=="phone","actual handset + order UI")
 var requested:Dictionary=FULL if max_order else {"tea":5}
 for k:String in requested:
  for i:int in requested[k]:await button(flow.plus[k])
 await button(flow.speed);await button(flow.confirm)
 var wanted:=true
 for k:String in requested:wanted=wanted and int(table.night.delivery.asked[k])==int(requested[k])
 check(wanted and is_equal_approx(table.night.delivery.due-table.night.delivery.phase_at,15.),"actual order controls quote physical order and 15 second express")
 await wait(.55)
 await focus("door");await button(head.primary);await wait(1.35)
 check(flow.mode=="peek","watch approach through real rear door")
 if not await until("approach",45.):check(false,"real van approaches");quit(2);return
 await wait(2.48);await frame("01-van-exit")
 await wait(2.45);await frame("02-walking")
 if not await until("knock",70.):check(false,"real van reaches destination");quit(2);return
 await wait(1.0);await frame("03-waiting")
 await swipe(Vector2(140.,0.),4);await wait(.48);await frame("03b-side-peek")
 await swipe(Vector2(-280.,0.),6);await wait(.43);await frame("03c-side-peek")
 check(peek_samples>0 and peek_separation>.06,"full lean cannot intersect courier's front silhouette")
 # Verify the real physical knock on the shut leaf, then peek and accept.
 await button(flow.return_button);await wait(5.15)
 check(closed_bag_clearance>.08,"full closed bag footprint clears the shut door")
 await focus("door");await button(head.primary);await wait(1.35)
 var walk_metrics:Dictionary=props.gait_metrics()
 check(steps>=5,"audible step cue events follow contact transitions")
 check(walk_metrics.samples>30,"sampled repeated planted sole contacts")
 check(walk_metrics.max_stance_frame_slide_m<.023,"walking stance frame drift remains below 23 mm")
 check(knock_samples>0 and center_knock_error<.06,"knock meets physical face of door")
 check(absf(arrivals.knock-arrivals.approach-8.)<.25,"native ledger and movement match")
 await button(flow.action);await wait(1.8)
 check(flow.mode=="bag" and table.night.delivery.phase=="open","acceptance uses live courier and physical bag")
 check(props.bag.get_parent()==props and props.bag_items.visible,"original bag presents hand-counted stock")
 var packed:Dictionary=table.night.delivery.packed.duplicate()
 var units:=0
 for k:String in Ledger.UNITS:units+=int(packed.get(k,0))
 check(props.visible_bag_count()==units,"only physically packed units are visible")
 if max_order:check(units<44 if claim else units==44,"deterministic real shortage or all 44 physical units")
 for k:String in Ledger.UNITS:
  check(props.bag_item_nodes(k).size()==int(packed.get(k,0)),"physical units for "+k)
 for cell:Node3D in props.bag_item_nodes("battery"):
  var cell_bounds:=item_bounds(cell)
  check(cell_bounds.position.x>=-.410 and cell_bounds.end.x<=.410 and cell_bounds.position.z>=-.270 and cell_bounds.end.z<=.270,"battery model fits inside original liner")
  for other:Node3D in props.bag_items.get_children():
   if other==cell or not other.visible:continue
   check(not cell_bounds.intersects(item_bounds(other)),"battery model does not intersect "+str(other.name))
 await frame("04-bag-front")
 await button(flow.inspect_left);await wait(.72);await frame("05-bag-angle")
 check(table.viewport.size==original_viewport,"scene viewport remains native throughout")
 if claim:
  await button(flow.claim_button);await wait(.72)
  for k:String in Ledger.UNITS:
   for i in FULL[k]-int(packed[k]):await button(flow.plus[k])
  await button(flow.confirm)
  check(flow.stock.discount,"true complaint records future discount")
  packed=FULL.duplicate()
 else:await button(flow.action)
 await wait(1.1)
 for k:String in Ledger.UNITS:
  var count:int=int(flow.stock.water_ml)/5000 if k=="water" else int(flow.stock[k])
  if max_order or k=="tea":check(count==int(packed.get(k,0)),"real handover adds physically delivered "+k)
 await button(flow.return_button);await wait(.55)
 await focus("door");await button(head.primary);await wait(1.35)
 await frame("06-departure")
 check(await until("idle",40.),"courier drives out of actual yard")
 print("COURIER_LIVE ",checks-failure,"/",checks,
  " ",{"film_frames":film_frame,"max_order":max_order,"items_delivered":units,"steps":steps,"skin_triangles":skin_triangles,"surfaces":surfaces,"knock_samples":knock_samples,
       "closed_bag_clearance_m":closed_bag_clearance,"peek_min_courier_clearance_m":peek_separation,"knock_error_m":center_knock_error,"approach_gait":walk_metrics,"all_gait":props.gait_metrics(),
       "native_viewport":table.viewport.size,"max_visible_triangles":peak_primitives})
 quit(0 if failure==0 else 1)
