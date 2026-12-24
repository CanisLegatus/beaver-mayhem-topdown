extends SceneTree
# Native recovery smoke. --structural-only checks the real rebuilt city atlas
# without depending on the separately baked frontier transport companion.
const Main=preload("res://scenes/main.tscn")
const Store=preload("res://scripts/investigation/save_store.gd")
const Civic=preload("res://scripts/world/civic_buildings.gd")
const Data=preload("res://scripts/world/world_data.gd")
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
const Yard=preload("res://scripts/jobs/yard.gd")
var bad:=0
var checks:=0
var g
func _initialize():run.call_deferred()
func check(ok:bool,label:String)->bool:
 checks+=1
 if not ok:bad+=1
 print("PASS " if ok else "FAIL ",label)
 return ok
func go(at:Vector2):
 if g.mode=="building":g._close_separate()
 g.player.position=at;g.level.stream_at(at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.strategy.update_structures();g.external_action_age=0.0
 await physics_frame;await process_frame
func check_atlas(model):
 var p:=Portals.new();p.setup(model)
 var visits:Dictionary={}
 for row:Dictionary in p.query(["civil_admin"]):
  var site:Dictionary=model.civic_sites[row.province].civil_admin
  var previous:Dictionary=site.previous_site
  var chunk:Dictionary=model.chunk_at(previous.cell)
  var still_present:bool=chunk.buildings.any(func(b):return b.get("id","")==previous.id)
  if row.id=="hq-"+row.province and p.at(previous.id).is_empty() and not still_present and row.door==site.door:
   visits[row.province]=true
 check(visits.size()==49 and p.query(["civil_admin"]).size()==49,"exactly one existing HQ in each of 49 sectors; former lots absent")
 check(p.query(["police"]).size()==49 and p.query(["hospital"]).size()==49,"all police stations and hospitals preserved")
 var site:Dictionary=model.civic_sites["zone-3-3"].civil_admin
 var previous:Dictionary=site.previous_site
 var duty:="duty-"+String(previous.id)
 var moved:="duty-"+String(site.id)
 var old_case:={"room_vitals":{duty:{"hp":21,"alive":true}}}
 var old_jobs:={"schema":1,"route":previous.id,"active":{"site":previous.id,"address":["civil_admin","civil_admin",previous.door,previous.cell],"shift":Yard.create("dispatch",205)}}
 var shift:Dictionary=old_jobs.active.shift.duplicate(true)
 Civic.relocate_saved_administration(model,old_case,old_jobs)
 check(old_case.room_vitals.get(moved,{}).get("hp")==21 and not old_case.room_vitals.has(duty),"existing secretary progress moved to the HQ")
 check(old_jobs.active.site==site.id and old_jobs.route==site.id and old_jobs.active.shift==shift,"exact old dispatcher address translated without modifying shift")
 var v2:=Store.WORLD_30X_NEIGHBORHOODS_PATH if model.world_pack.layout_id==Store.FixedSave.NEIGHBORHOOD_LAYOUT else Store.WORLD_30X_METROPOLIS_V2_PATH
 check(Store.fixed_path_for(model)==v2 and Store.fixed_layout_for(v2)!=Store.fixed_layout_for(Store.WORLD_30X_METROPOLIS_PATH),"metropolis v2 remains an isolated save slot")
func death():
 g.player.hit_grace=0.0;g.player.locomotion.invulnerable=0.
 var money:int=g.money
 var count:int=g.strategy.respawns
 g.player.damage(g.player.hp+100)
 if not check(g.death_presentation_active() and g.mode=="dead","fatal damage starts shared death before ordinary recovery"):return
 g.restart();g.resume()
 check(g.death_presentation_active() and g.money==money,"inputs cannot skip the cinematic or charge early")
 var started:=Time.get_ticks_msec()
 while g.death_presentation_active() and Time.get_ticks_msec()-started<12000:await process_frame
 print("DEATH_WALL_MS ",Time.get_ticks_msec()-started)
 check(not g.player.dead and g.strategy.respawns==count+1 and g.mode=="building" and g.active_portal.get("kind")=="hospital" and g.money==int(money*.5),"one ordinary safe-hospital recovery after the camera effect")
func run():
 if "--structural-only" in OS.get_cmdline_user_args():
  var m:=Data.new();var pack:=Pack.new()
  if not check(pack.open_into(m) and pack.install_metropolis(m) and Civic.consolidate_hq(m),"original atlas plus live HQ transformation"):quit(1);return
  check_atlas(m)
 else:
  g=Main.instantiate();root.add_child(g)
  var until:=Time.get_ticks_msec()+90000
  while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
  if not check(g.level!=null and g.level.model.world_pack.layout_id in [Store.FixedSave.METROPOLIS_V2_LAYOUT,Store.FixedSave.NEIGHBORHOOD_LAYOUT],"normal game boots modern metro layout"):quit(1);return
  g.resume()
  check_atlas(g.level.model)
  var site:Dictionary=g.level.model.civic_sites["zone-3-3"].civil_admin
  var former:Dictionary=site.previous_site
  await go(former.rect.get_center())
  check(not g.level.blocked(former.rect.get_center(),1.0),"removed administration left no collision")
  await go(site.approach)
  var state=g.strategy.state
  var owner:="beaver" if state.territories[site.province].owner!="beaver" else "spacex"
  state.change_owner(site.province,owner)
  check(g.building_portals.resolve(g.level,site.id).get("faction")==owner and g.building_portals.at(site.id).door==site.door,"capture changes owner, not HQ address")
  g.enter_building()
  check(g.mode=="building" and g.separated.service_action=="civil_registry","street entry mounts the real civic room")
  g.money=900
  await death()
  await go(site.approach+Vector2(70.,42.))
  await death()
  g.queue_free();await process_frame;await process_frame
 print("METROPOLIS_RESTORATION_CHECKS ",checks," failures=",bad)
 quit(0 if bad==0 else 1)
