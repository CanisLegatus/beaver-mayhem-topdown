extends SceneTree
const Game=preload("res://scripts/game.gd")
const LiveMap=preload("res://scripts/strategy/live_map.gd")
var g
var checks:=0
var bad:=0
var captures:=""
func _initialize():run.call_deferred()
func ck(ok:bool,msg:String):
 checks+=1
 if not ok:bad+=1;printerr("FAIL "+msg)
 else:print("PASS "+msg)
func wait_frames(n:=3):
 for _i in n:await process_frame
func snap(n:String):
 if captures.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 ck(root.get_texture().get_image().save_png(captures.path_join(n+".png"))==OK,"native "+n)
func button_at(node:Node,caption:String)->Button:
 for n in node.find_children("*","Button",true,false):
  if n.text==caption:return n
 return null
func click(control:Control):
 for pressed in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=control.get_global_rect().get_center();e.pressed=pressed
  root.push_input(e,true);await process_frame
func car_touch(key:String,idx:int,pressed:bool):
 var h=g.personal_car.hud
 var e:=InputEventScreenTouch.new()
 e.index=idx;e.position=h.get_global_transform_with_canvas()*h.regions[key].get_center();e.pressed=pressed
 g._input(e)
func run():
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):captures=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g)
 var end:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if g.level==null:quit(1);return
 g.mode="residence";g._confirm_residence("beaver-bank-127")
 if g.mode!="home" or not is_instance_valid(g.personal_car):quit(1);return
 g._close_home();await wait_frames()
 g.sound.muted=true
 var b=g.work_board
 var offers:Dictionary=b.vacancies()
 b.open();b.screen.list_jobs({});await wait_frames()
 ck(g.mode=="jobs" and not offers.is_empty(),"real job listing opened")
 var labels:=0
 for node in b.screen.content.find_children("*","Label",true,false):
  if not node.has_meta("metro_for"):continue
  var id:=str(node.get_meta("metro_for"))
  var place:Dictionary=offers.get(id,{})
  if place.is_empty():continue
  var nearest:Dictionary={};var d:=INF
  for s in g.transit_network.stops:
   if s.mode!="metro":continue
   var xy:Vector2=s.get("street_entrance",s.position)
   var dist:float=xy.distance_squared_to(place.approach)
   if dist<d or (dist==d and str(s.id)<str(nearest.get("id",""))):nearest=s;d=dist
  ck(not nearest.is_empty() and node.text=="м. "+str(nearest.name) and node.get_meta("metro_id")==nearest.id,"listing nearest real metro "+id)
  labels+=1
 ck(labels>0,"at least one station annotation")
 await snap("01-listing")
 b.leave()
 var job:="baker" if offers.has("baker") else "loader"
 if not offers.has(job):quit(1);return
 var p:Dictionary=offers[job]
 g.player.position=p.approach;g.level.stream_at(p.approach,true)
 b.open()
 b.screen.detail(job,p);await wait_frames()
 var start:=button_at(b.screen,"Начать смену")
 ck(is_instance_valid(start) and not start.disabled,"actual employer start button")
 if start==null:quit(1);return
 await click(start);await wait_frames()
 ck(b.contract.get("site","")==p.id and b.contract.id==job,"actual shift accepted at employer")
 if b.contract.is_empty():quit(1);return
 b.leave();await wait_frames()
 var target:Dictionary=b.navigation_target()
 ck(target.id==p.id and target.active and target.position==p.approach,"active map point is exact registered place of work")
 var car=g.personal_car
 g.level.stream_at(car.position,true)
 var pos:Vector2=car.position.move_toward(g.level.home_site.door,82.)
 g.player.position=pos;g.camera.reset_smoothing();await wait_frames()
 ck(car.can_board(),"owned vehicle can board from actual driveway")
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;g._input(e);await wait_frames()
 ck(g.driving_personal_car(),"actual car entered")
 car.hud._process(.2);await wait_frames()
 ck(car.hud.cockpit and not car.hud.job_caption.is_empty() and car.hud.job_caption==b.navigation_caption(car.position),"destination badge survives while driving")
 car_touch("gas",1,true)
 for i in 45:await physics_frame
 car_touch("gas",1,false)
 car.hud._process(.2)
 ck(g.driving_personal_car() and b.contract.site==p.id and car.hud.job_caption==b.navigation_caption(car.position),"driving updates destination badge without cancelling shift")
 await snap("02-cockpit-job")
 car_touch("map",2,true);car_touch("map",2,false);await wait_frames()
 ck(g.mode=="map","cockpit map button opens full map")
 var map
 for n in g.view.panel.get_children():
  if n is LiveMap:map=n;break
 ck(map!=null and map.job_pin().id==p.id,"full map uses the same active address")
 if map!=null:
  var work_button:=button_at(g.view.panel,"К РАБОТЕ")
  ck(work_button!=null,"work map recenter control")
  if work_button:await click(work_button)
  ck(Rect2(Vector2.ZERO,Vector2.ONE*map.MAP_SIZE).has_point(map.offset+Vector2(target.position)*map.MAP_SCALE*map.zoom),"work marker visible when recentered")
  for key in map.atlas.visible_layers:map.atlas.visible_layers[key]=false
  map.apply_layers(false)
  ck(map.job_pin().id==p.id,"personal map marker independent of faction/transit layers")
  await snap("03-map-work")
 print("JOB NAV ",checks-bad,"/",checks)
 quit(bad)
