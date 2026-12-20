extends SceneTree
const Main=preload("res://scenes/main.tscn")
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Link=preload("res://scripts/transit/metro_interchange.gd")
const Station=preload("res://scripts/transit/metro_station.gd")
var g
var failures:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String)->bool:
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",msg)
 return ok
func frames():
 await process_frame;await physics_frame
func walk(s,target:Vector2)->bool:
 for _i in 1300:
  if s.pose.distance_to(target)<.09:return true
  s._walk_step(s.pose.move_toward(target,.085))
 return false
func run():
 g=Main.instantiate()
 root.add_child(g)
 var until:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":quit(1);return
 g.resume()
 var board=g.work_board
 var counts:Dictionary={}
 for job in board.worksites.values():counts[job]=int(counts.get(job,0))+1
 check(board.sparse_worksites and counts.size()==5 and board.worksites.size()==17,"17 fixed addresses and all 5 trades on the real map")
 var map=preload("res://scripts/strategy/live_map.gd").new()
 map.setup(g,func(_id):pass);root.add_child(map);map.apply_view()
 check(not map.local_road_canvas.visible,"overview keeps secondary streets tucked away")
 map.zoom=48.;map.offset=Vector2.ONE*225.-Vector2(103620.,102820.)*map.MAP_SCALE*map.zoom;map.apply_view()
 check(map.local_road_canvas.visible and map.local_road_lines.size()>0 and map.local_road_area.get_area()<180,"city zoom reveals authored side streets without scanning the world")
 map.queue_free()
 var st=g.strategy.state
 var site:Dictionary=g.level.model.civic_sites["zone-3-3"].civil_admin
 var territory:Dictionary=st.territories[site.province]
 g.player.position=site.approach;g.level.stream_at(site.approach,true)
 g.strategy.update_structures();g.external_action_age=0.;await frames()
 if not check(g._enter_resolved_building(g.building_portals.resolve(g.level,site.id)),"real door opens the integrated administrative building"):quit(1);return
 for room:Dictionary in g.separated.plan.rooms:
  if room.kind!=g.separated.plan.service_room:continue
  var r:=Rect2i(room.rect)
  for y in range(r.position.y,r.end.y):
   for x in range(r.position.x,r.end.x):
    var cell:=Vector2i(x,y)
    if g.separated._free(cell):g.separated.avatar=g.separated._centre(cell);break
   if g.separated.at_service():break
 g._open_administration_terminal()
 var f:="beaver" if territory.owner!="beaver" else "spacex"
 st.treaties.erase(st.pair(f,territory.owner))
 if not check(g.administration_open and g.strategy.begin_capture(territory.id,f),"capture declared at the actual terminal"):quit(1);return
 g.resume();territory.militia.clear();territory.garrison=0;st.leaders.records.clear();st.capture_duration=1.35
 await create_timer(.24).timeout
 check(g.mode=="building" and territory.capture==0.,"capture waits inside")
 g._close_separate()
 await create_timer(.24).timeout
 check(territory.capture>.08 and territory.capture<.40,"capture advances once on the true exterior apron")
 await create_timer(1.6).timeout
 check(territory.owner==f and g.strategy.held=="","exterior hold changes ownership without an indoor shortcut")
 for faction in st.FACTIONS:st.reputation[faction]=-80
 check(g.strategy.civic_hospital_for(g.player.position).is_empty(),"scenario excludes every clinic")
 var before:int=g.money
 g.player.hit_grace=0.;g.player.locomotion.invulnerable=0.
 g.player.damage(g.player.hp+100)
 var timeout:=Time.get_ticks_msec()+12000
 while g.death_presentation_active() and Time.get_ticks_msec()<timeout:await process_frame
 check(g.mode=="home" and not g.player.dead and g.money==int(before*.5),"no eligible clinic recovers at home once")
 var stops:Array=g.transit_network.stops.filter(func(a):return a.mode=="metro")
 var stop:Dictionary={}
 for row:Dictionary in stops:
  var routes:Array=g.transit_network.lines.filter(func(x):return x.mode=="metro" and row.id in x.stop_ids and x.get("service_class","")!="express")
  if routes.size()>1:stop=row;break
 if stop.is_empty():quit(1);return
 var s:=Station.new()
 s.setup(g,stop);root.add_child(s)
 s.ticket=true;s.pose=Vector2(6.7,Track.LANDING)
 check(walk(s,Vector2(Track.BRIDGE_X,Track.LANDING)) and walk(s,Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING)) and walk(s,Vector2(6.7,Track.MIRROR-Track.LANDING)),"walk across both tracks on the raised bridge")
 var beam:=Vector3(10.09,Track.DECK_Y+3.78,23.1)
 var bounds:=Vector3(1.92,.17,4.02)
 check(Track.bridge_plan_blocked(beam,bounds) and not Track.bridge_plan_blocked(s.gallery.profile_mount(beam,bounds,0.),bounds),"formerly clipping beam is outside the actual passenger envelope")
 var side:=1 if not s.services_plan.adjacent(1).is_empty() else -1
 var prior:int=s.services_plan.hall
 s.pose=Vector2(Link.X*side,16.58)
 var fits:=walk(s,Vector2(Link.X*side,Link.Z)) and walk(s,Vector2((Link.MID-.02)*side,Link.Z))
 s._walk_step(Vector2((Link.MID+.04)*side,Link.Z))
 check(fits and s.services_plan.hall==prior+side and walk(s,Vector2(-Link.X*side,Link.Z)) and walk(s,Vector2(-Link.X*side,16.65)),"actual route passes through adjoining corridor and second hall")
 print("METROPOLIS_RECOVERED_HOTFIX ",checks," checks, ",failures," failures")
 quit(0 if failures==0 else 1)
