extends SceneTree
## --headless --fixed-fps 60 --script tests/atlas_navigation.gd -- --district-world-next --seed=42 [wide]
const Live=preload("res://scripts/strategy/live_map.gd")
var g
var m
var errors:=0
var count:=0
var anchor:=0.
var center:=Vector2(225,225)
var stop:Dictionary
var entrance:Vector2
var mode:=""

func _initialize():call_deferred("run")

func check(ok,label):
 count+=1
 if not ok:
  errors+=1
  print("FAIL ",label)

func frames():
 await process_frame;await process_frame;await process_frame

func screen(w:Vector2)->Vector2:return m.offset+w*m.zoom*m.MAP_SCALE
func world(p:Vector2)->Vector2:return (p-m.offset)/(m.zoom*m.MAP_SCALE)
func touch(index:int,p:Vector2,down:bool,cancel:=false,twice:=false):
 var e=InputEventScreenTouch.new();e.index=index;e.position=m.get_global_transform()*p;e.pressed=down;e.canceled=cancel;e.double_tap=twice
 root.push_input(e,true)

func move(index:int,p:Vector2,delta:Vector2):
 var e=InputEventScreenDrag.new();e.index=index;e.position=m.get_global_transform()*p;e.relative=delta
 root.push_input(e,true)

func button(p:Vector2,key:int,down:bool):
 var e=InputEventMouseButton.new();e.position=p;e.button_index=key;e.pressed=down
 root.push_input(e,true)

func click(btn):
 var at=btn.get_global_rect().get_center()
 var mot=InputEventMouseMotion.new();mot.position=at
 root.push_input(mot,true)
 check(root.gui_get_hovered_control()==btn,"actual hit on "+btn.text)
 button(at,1,true);button(at,1,false)

func find_button(label):
 for node in g.view.panel.get_children():
  if node is Button and node.text==label:return node
 return null

func zoom_to(pt,which):
 m.zoom=which
 m.offset=center-pt*m.zoom*m.MAP_SCALE
 m.apply_view()

func shot(title):
 if DisplayServer.get_name()=="headless":return
 for param in OS.get_cmdline_user_args():
  if param.begins_with("capture="):
   var folder=param.trim_prefix("capture=")
   DirAccess.make_dir_recursive_absolute(folder)
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(folder.path_join("map-"+mode+"-"+title+".png"))==OK,"save "+title)

func run():
 mode="wide" if "wide" in OS.get_cmdline_user_args() else "compact"
 root.size=Vector2i(1200 if mode=="wide" else 960,540)
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.content_scale_size=root.size
 g=preload("res://scripts/game.gd").new();root.add_child(g)
 await frames()
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var s=g.strategy.state
 stop=g.transit_network.stop("metro:zone-4-2")
 if stop.is_empty():stop=g.transit_network.stops.filter(func(x):return x.mode=="metro")[0]
 entrance=stop.get("street_entrance",stop.position)
 var hospital:Dictionary=g.building_portals.at("civic-hospital-zone-4-1")
 var police:Dictionary=g.building_portals.at("civic-police-zone-4-1")
 g.level.stream_at(g.building_portals.resolve(g.level,hospital.id,g.player.position).approach,true)
 g.level.stream_at(g.building_portals.resolve(g.level,police.id,g.player.position).approach,true)
 g.player.position=entrance
 g.level.stream_at(entrance,true)
 var memory=OS.get_static_memory_usage()
 var opened=Time.get_ticks_usec()
 g.view.toggle_map()
 var cost=Time.get_ticks_usec()-opened
 await frames()
 m=g.view.panel.get_children().filter(func(n):return n.get_script()==Live)[0]
 var initial=m.selected
 var bytes=OS.get_static_memory_usage()-memory
 print("setup ",m.prepared_us," us entire panel ",cost," us Δ",bytes," B (process static memory)")
 check(m.atlas.lod==0 and s.territories.size()==50 and m.zoom==1.,"49 provinces + frontier overview")
 check(m.atlas.index[stop.id].pos==entrance and m.atlas.routes.size()>1,"native entrance and lines")
 check(m.atlas.routes.all(func(r):return g.transit_network._line_index.has(r.id)),"no phantom routes")
 await shot("overview")
 var a=Vector2(155,230);var b=Vector2(275,230)
 var at=world((a+b)/2.)
 touch(1,a,true);touch(2,b,true)
 for k in 6:
  a+=Vector2(-12,3);b+=Vector2(19,-2)
  move(1,a,Vector2(-12,3));move(2,b,Vector2(19,-2))
  anchor=maxf(anchor,screen(at).distance_to((a+b)*.5))
 touch(2,b,false);var before=m.offset
 move(1,a+Vector2(14,5),Vector2(14,5));touch(1,a+Vector2(14,5),false)
 check((m.offset-before).distance_to(Vector2(14,5))<.1,"pinch ending on one finger continues pan")
 check(m.selected==initial and m.atlas.pin.is_empty(),"pinch never selects")
 await frames()
 check(m.atlas.lod==1 and m.zoom>2.,"district density")
 await shot("district")
 var p=Vector2(230,205)
 var mouse=m.get_global_transform()*p
 at=world(p)
 for i in 4:
  button(mouse,MOUSE_BUTTON_WHEEL_UP,true);button(mouse,MOUSE_BUTTON_WHEEL_UP,false)
  anchor=maxf(anchor,screen(at).distance_to(p))
 check(anchor<=2.,"midpoint + mouse anchor "+str(anchor))
 before=m.offset
 button(mouse,1,true)
 var drag=InputEventMouseMotion.new();drag.relative=Vector2(-17,11);drag.position=mouse+drag.relative;drag.button_mask=MOUSE_BUTTON_MASK_LEFT
 root.push_input(drag,true);button(drag.position,1,false)
 check((m.offset-before).distance_to(drag.relative)<.1 and m.selected==initial,"mouse pan no accidental selection")
 touch(7,center,true);touch(7,center,false,true)
 touch(8,center,true);m.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);touch(8,center,false)
 check(m.atlas.pin.is_empty() and m.fingers.is_empty(),"system cancel + focus loss")
 # Match physical street density, not a fixed multiplier on the world overview.
 zoom_to(entrance,.25/m.MAP_SCALE)
 await frames()
 check(m.atlas.lod==2 and m.atlas.cells<40 and m.atlas.strokes>0,"street subregion")
 check(m.atlas.live.has(stop.id),"visible stop")
 if not m.atlas.live.has(stop.id):quit(1);return
 touch(3,center,true)
 var item=m.atlas.live[stop.id];m.atlas.live.erase(stop.id)
 touch(3,center,false);m.atlas.live[stop.id]=item
 check(m.atlas.pin.is_empty(),"lost held ID cannot pick another marker")
 touch(4,center,true);touch(4,center,false)
 check(m.atlas.pin.get("id")==stop.id and m.selected==stop.zone,"select physical stop and district")
 before=m.offset
 var selected_zoom=m.zoom
 for name in ["services","transit","strategy","all"]:
  click(m.layer_buttons[name]);await frames()
  check(m.atlas.layer==name and m.offset==before and m.zoom==selected_zoom and m.atlas.pin.get("id")==stop.id,"persistent "+name)
  check(m.atlas.live.has(stop.id)==(name in ["transit","all"]),"filter "+name)
  check(m.layer_buttons[name].size.y>=48,"48 logical "+name)
 var old_emulation=Input.emulate_mouse_from_touch
 Input.emulate_mouse_from_touch=false
 for kind in ["transit","all"]:
  var p0=m.get_global_transform().affine_inverse()*m.layer_buttons[kind].get_global_rect().get_center()
  touch(7,p0,true);touch(7,p0,false);await frames()
  check(m.atlas.layer==kind and m.atlas.pin.id==stop.id,"native touch layer "+kind)
 Input.emulate_mouse_from_touch=old_emulation
 await shot("street")
 click(find_button("ЛЕГЕНДА"));await frames()
 var panel=g.view.strategy_view
 check(panel.legend_scroll.visible and not panel.details_scroll.visible and m.size==Vector2.ONE*450,"legend separate")
 var scroll=panel.legend_scroll
 button(scroll.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN,true);button(scroll.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN,false);await frames()
 check(scroll.scroll_vertical>0 and m.offset==before and m.zoom==selected_zoom,"scroll legend without panning map")
 click(find_button("ЛЕГЕНДА"));await frames()
 check(panel.details_scroll.visible and not panel.legend_scroll.visible and m.selected==stop.zone,"return to province")
 click(find_button("Снять"));await frames()
 check(m.atlas.pin.is_empty(),"clear")
 print("pois ",m.atlas.services.keys())
 for portal in [hospital,police]:
  zoom_to(portal.door,18.)
  await frames()
  check(m.atlas.live.has(portal.id),"visible "+portal.id)
  touch(3,center,true);touch(3,center,false)
  check(m.atlas.pin.get("id")==portal.id and m.atlas.pin.get("access")==g.building_portals.resolve(g.level,portal.id,g.player.position).approach,"resolved entrance "+portal.id)
  check(m.atlas.lots>0,"real footprint "+portal.id)
  await shot(portal.kind)
 check(m.atlas.services.values().all(func(s):return s.visible),"no secret markers")
 var selected_pin=m.atlas.pin.id
 touch(3,center,true);touch(2,center+Vector2(40,0),true)
 touch(3,center,false);touch(2,center+Vector2(40,0),false)
 check(m.atlas.pin.id==selected_pin,"last pinch finger cannot drop a pin")
 var twice=Vector2(134,160)
 touch(2,twice,true);touch(2,twice,false);var z=m.zoom
 touch(2,twice,true,false,true);touch(2,twice,false)
 check(m.zoom>z and m.atlas.pin.id==selected_pin,"double tap zoom preserves previous navigation")
 var saved=m.atlas.pin.id
 g.resume();await frames()
 g.view.toggle_map();await frames()
 m=g.view.panel.get_children().filter(func(n):return n.get_script()==Live)[0]
 check(m.atlas.pin.get("id")==saved,"same campaign pin on reopen")
 print("reopened map ",m.prepared_us," us")
 check(m.prepared_us<cost,"warm cache")
 var id=police.id
 var was=police.building.get("destroyed",false)
 police.building["destroyed"]=true
 for i in 12:await process_frame
 check(m.atlas.pin.is_empty(),"destroyed portal invalidates saved pin")
 police.building["destroyed"]=was
 var cells=0;var labels=0;var lots=0;var paths=0;var markers=0;var connections=0
 var timings=[];var gesture=[];var dense={}
 var alive=s.time
 var mem=OS.get_static_memory_usage()
 for i in 180:
  var start=Time.get_ticks_usec()
  if i%30==0:zoom_to(hospital.door,[1.1,2.4,5.8,9.,16.,20.][i/30])
  m.offset+=Vector2(cos(i*.17)*10,sin(i*.19)*8.);m.apply_view()
  gesture.append(Time.get_ticks_usec()-start)
  await process_frame
  timings.append(m.frame_us)
  if m.atlas.lod==2:dense[i]=m.frame_us
  paths=maxi(paths,m.atlas.strokes);cells=maxi(cells,m.atlas.cells);labels=maxi(labels,m.atlas.captions);connections=maxi(connections,m.atlas.connections);lots=maxi(lots,m.atlas.lots);markers=maxi(markers,m.atlas.live.size())
 timings.sort();gesture.sort()
 print("MAP ",mode," anchor=",anchor," frame callback p50/95/max us=",timings[90],"/",timings[171],"/",timings[179]," gesture p95 us=",gesture[171]," cells=",cells," paths=",paths," captions=",labels," lines=",connections," visible POI=",markers," lots=",lots," memory Δ=",OS.get_static_memory_usage()-mem)
 var dense_times=dense.values();dense_times.sort();print("street p95 us=",dense_times[int(.95*dense_times.size())])
 check(timings[90]>0 and s.time>alive,"real Canvas draw and advancing world")
 check(cells<48 and lots>0 and labels<=12,"bounded street draw")
 touch(4,center,true)
 g.resume();await frames()
 check(not is_instance_valid(m) or m.fingers.is_empty(),"dismiss clears held gesture")
 g.queue_free();await frames()
 print("MAP ",mode," checks ",count-errors,"/",count)
 quit(int(errors>0))
