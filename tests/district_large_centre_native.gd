extends "res://tests/district_centre_route.gd"
const Surface=preload("res://scripts/world/district_centre.gd")
const District=preload("res://scripts/world/campaign_districts.gd")

func press_action(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 press(at,true,5);await frames(2);press(at,false,5);await frames(4)

func verify_service(model,id:String,label:String)->void:
 var site:Dictionary=g.building_portals.at(id)
 if not check(not site.is_empty(),"known "+label+" portal"):return
 var raw:Vector2=site.approach
 var point:Vector2=site.get("road_entry",raw+Vector2(site.normal)*125.)
 await fixture(point)
 var safe:Dictionary=g.building_portals.resolve(g.level,id,point)
 if not check(not safe.is_empty(),"clear native "+label+" threshold"):return
 check(await walking(PackedVector2Array([safe.approach])),"walkable approach "+label)
 await frames(10)
 var actual:Dictionary=g.nearby_building()
 if check(actual.get("id","")==id,"visible correct door "+label):
  var hud=g.view.hud
  await press_action(hud.building_button if hud.building_button.visible else hud.interact)
  check(g.mode=="building" and g.active_portal.id==id,"real interior entry "+label)
  if g.mode=="building":
   g._close_separate()
   await frames(6)

func _run()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g);await process_frame
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var model=g.level.model
 var core:Dictionary=model.district_centre
 var pilot:Dictionary=model.district_pilot
 if not check(model.generation==10 and g.world_seed==42 and not core.get("pedestrian_only",[]).is_empty(),"real Gen10 transaction; no reading proposed figures"):quit(1);return
 var zone:String=pilot.plaza.zone
 var core_cells:=Surface._core_cells(model,zone)
 var cut:Array=core.pedestrian_only
 var asphalt_before:=0.
 var asphalt_after:=0.
 for cell:Vector2i in core_cells:
  var live:Array=model.country.nearby_segments(cell)
  var previous:=live.duplicate()
  for lane:Dictionary in cut:
   if District.collision_with_route(Rect2(Vector2(cell)*800.,Vector2.ONE*800.),lane,lane.width*.5):previous.append(lane)
  asphalt_before+=Surface.fraction(previous,cell)
  asphalt_after+=Surface.fraction(live,cell)
 print("GEN10 CORE local ",core.before," -> ",core.after," walk ",core.walk_pct," density delta ",core.built_margin," fixed 3x3 asphalt ",asphalt_before/9.," -> ",asphalt_after/9.," actual doors ",core.frontage.size())
 check(core.before-core.after>=4. and core.walk_pct>=8. and core.built_margin>=.30,"all local paved/walk gates and equal 3x3 density gate")
 var graph:AStar2D=model.country.graph
 for edge:Dictionary in cut:
  var a:=graph.get_closest_point(edge.a)
  var b:=graph.get_closest_point(edge.b)
  var exact:=graph.get_point_position(a).is_equal_approx(edge.a) and graph.get_point_position(b).is_equal_approx(edge.b)
  check(edge.usage=="walk" and (not exact or not graph.are_points_connected(a,b,true)),"same removed edge no longer driveable")
  check(not model.country.nearby_segments(core.cell).any(func(r):return r.a==edge.a and r.b==edge.b),"not painted as road and declared walk")
 car_proof(model,core)
 await fixture(pilot.plaza.approach)
 sprite_proof(model,core)
 check(await walking(pilot.market_stall_walk),"player walks to native market")
 var back_to_apron:PackedVector2Array=pilot.market_stall_walk.duplicate();back_to_apron.reverse()
 check(await walking(back_to_apron),"back from market to city pedestrian apron")
 check(await walking(pilot.market_walk),"new square → same vendor's actual shop")
 var shop:Dictionary=g.nearby_building()
 check(shop.get("id","")==pilot.shop.portal_id,"shop interactable by native context")
 var back:PackedVector2Array=pilot.market_walk.duplicate();back.reverse()
 check(await walking(back) and await walking(pilot.centre_to_suburb),"back through pedestrian hub and onto real suburb station")
 var subway:Dictionary=g.nearby_transit()
 check(subway.get("id","")=="metro:"+str(pilot.origin_station.zone),"verified original required metro action")
 for lot:Dictionary in core.frontage:
  check(lot.cell in core_cells,"compaction counts only physical addresses in the fixed inner 3×3")
  await fixture(lot.road_join)
  var path:PackedVector2Array=lot.path.duplicate();path.reverse()
  check(await walking(path),"foot approach extra "+lot.portal_id)
  await frames(8)
  var here:Dictionary=g.nearby_building()
  print("GEN10 CORE door ",lot.portal_id," selected ",here.get("id","")," actor ",g.player.position)
  if check(here.get("id","")==lot.portal_id,"correct new threshold"):
   var hud=g.view.hud
   await press_action(hud.building_button if hud.building_button.visible else hud.interact)
   check(g.mode=="building" and g.active_portal.id==lot.portal_id,"tap opens the intended house")
   if g.mode=="building":g._close_separate();await frames(5)
 var police:Dictionary=model.civic_sites.get(zone,{}).get("police",{})
 if check(not police.is_empty(),"same territory has real police service"):
  await verify_service(model,police.id,"police")
 check(max_move<=5.,"actual player traversed without jumps")
 print("GEN10 CORE NATIVE ",passed,"/",passed+failed,", physical frames ",walk_frames," max ",max_move)
 g.queue_free();await process_frame
 quit(1 if failed else 0)
