extends "res://tests/district_pilot_walk.gd"
const O=preload("res://scripts/visual/octant_art.gd")
const CrowdLayout=preload("res://scripts/transit/metro_crowd_layout.gd")
var capture:=""
var station_key:="metro:zone-4-3"
var dense:=false
func shot(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func record_clip(label:String, count:int, metro:=false)->void:
 var last:Dictionary={}
 var movement:=0.0
 var pilot_states:Dictionary={}
 for frame in count:
  if metro:station._advance(1./30.)
  await process_frame
  await RenderingServer.frame_post_draw
  if frame%2==0:
   root.get_texture().get_image().save_jpg(capture.path_join("%s-%04d.jpg"%[label,frame/2]),.87)
   if metro:
    for row in station.gallery.riders.flow.residents:
     var id:int=row.id;var p:Vector2=row.p
     if last.has(id) and p.distance_to(last[id])<5.:movement+=p.distance_to(last[id])
     last[id]=p;pilot_states[str(row.look)+":"+str(row.gait_pose)]=true
   else:
    for row in g.strategy.local_crowd.people:
     if not is_instance_valid(row.actor):continue
     var p:Vector2=row.actor.position
     if O.animated(row.actor.identity):
      pilot_states[str(row.actor.identity)+":"+str(row.actor.octants.frame_for(row.actor.identity))]=true
     var id:int=row.actor.get_instance_id()
     if last.has(id):movement+=p.distance_to(last[id])
     last[id]=p
 print("CLIP ",label," pedestrian movement total ",movement," unique walkers ",last.size()," pilot phases ",pilot_states.keys())
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture=arg.trim_prefix("--capture-dir=")
  if arg.begins_with("--metro-stop="):station_key=arg.trim_prefix("--metro-stop=")
  if arg=="--dense":dense=true
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":quit(1);return
 g.resume();g.money=400;g.sound.muted=true;g.set_immortal(true);g.strategy.state.time=0.1 if dense else 50.
 var pick:Dictionary=g.transit_network.stop(station_key)
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 var crowd=g.strategy.local_crowd
 var matched:=false
 var city=g.level.model.civilians
 var residents:Array=g.level.model.investigation.people.values().filter(func(row):return city.nominal_household(row))
 if dense:
  var centre:Vector2=g.transit_network.stop("metro:zone-3-3").position
  residents.sort_custom(func(a,b):return city.door(city.buildings[a.home_building]).distance_squared_to(centre)<city.door(city.buildings[b.home_building]).distance_squared_to(centre))
  var seen:Dictionary={}
  residents=residents.filter(func(row):
   if seen.has(row.home_building):return false
   seen[row.home_building]=true;return true)
 for i in range(mini(12,residents.size())):
  var row:Dictionary=residents[i if dense else posmod(i*9,residents.size())]
  var choose:Vector2=city.door(city.buildings[row.home_building])
  g.player.position=choose;g.level.stream_at(choose,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
  var cell:=Vector2i((choose/800.).floor())
  if not dense:g.strategy.state.territories[g.strategy.state.key(cell)]["population_density"]=1.0
  for j in 22:crowd.maintain(choose,Rect2(choose-Vector2(350,240),Vector2(700,480)))
  if not crowd.people.is_empty():break
 for i in 60:crowd._process(.03)
 for row in crowd.people:
  if is_instance_valid(row.actor) and O.animated(row.actor.identity) and row.actor.visual.texture is AtlasTexture:
   matched=true;g.player.position=row.actor.position+Vector2(100,80);g.level.stream_at(g.player.position,true);g.camera.reset_smoothing();g.camera.force_update_scroll();break
 _check(matched,"real world resident uses shared directional texture")
 # The camera is an ordinary stationary player camera. Let the active world
 # and its real NPC controllers tick instead of posing the cast.
 await record_clip("street",240 if dense else 300)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.;g.strategy.state.time=690.
 await _frames()
 await _tap(g.view.hud.transit_button,"station via real street HUD");await _frames();station=g.separated
 if not station:quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk to cashier")
 await _tap(station.action,"fare")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"walk to platform")
 if not station.ticket:quit(1);return
 var flow=station.gallery.riders.flow
 var poses:Dictionary={};var headings:Dictionary={};var active_counts:Dictionary={}
 var valid_frames:=true
 for i in 750:
  station._advance(1./30.)
  for r in flow.residents:
   var current:=int(r.get("gait_pose",0));poses[current]=true;headings[int(r.get("octant",0))]=true
   var art:=maxi(0,CrowdLayout.LOOKS.find(r.look));var atlas_count:=int(CrowdLayout.FRAME_COUNTS[art])
   if current>0:active_counts[r.look]=atlas_count
   if current<0 or current>atlas_count:valid_frames=false
 _check(flow.residents.size()>10,"resident population on real platform")
 _check(flow.batches.size()>0 and flow.quad.material.get_shader_parameter("citizen_atlas").get_size()==Vector2(CrowdLayout.GRID*CrowdLayout.TILE),"same batched renderer with directional gait atlas")
 # Only movers can exercise a frame. Stationary visitors have frame zero;
 # never require a 12-pose look to walk if all its actors remain seated.
 var moving_max:=0
 for n in active_counts.values():moving_max=maxi(moving_max,int(n))
 _check(valid_frames and moving_max>=8 and poses.size()>=9 and headings.size()==8,"real commuters change gait and yaw with valid atlas frames")
 station.yaw=0.;station._advance(.001)
 await record_clip("metro",240 if dense else 300,true)
 if dense:
  station.yaw=-PI*.5;station._advance(.001)
  await record_clip("platform",180,true)
 print("RUNTIME OCTANTS ",checks-failures,"/",checks," crowd ",flow.residents.size()," poses ",poses.keys()," headings ",headings.keys()," moving look counts ",active_counts)
 quit(1 if failures>0 else 0)
