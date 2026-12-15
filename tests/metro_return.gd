extends "res://tests/metro_map_transfer.gd"
## Deliberately miss the interchange, return on the other service, wait
## through multiple full timetable cycles and walk back out at the origin.
var hub:=""
var repeated:={}
var trips:=0
var rider_stall:=0
var direction_names:={}
var other_line:Dictionary={}

func _signs(terminal:String)->void:
 var outside=station.gallery.destination[0].text
 var inside=station.gallery.destination[3].text
 print("Service ",station.line.name," ",station.current_stop.name," to ",terminal," | outside=",outside," inside=",inside," status=",station.status.text)
 for i in station.gallery.destination.size():
  var panel=station.gallery.destination[i]
  _check(panel.text==(station.next_stop.name if i>1 and i%2==1 else terminal),"actual side, nose and interior for "+terminal)
 _check(inside==station.next_stop.name,"inside points to next stop")
 _check(station.metro_map.live.terminal==terminal,"map terminal is also physical terminal")

func _ride(to:String)->void:
 _check(_in_motion(),"departs in service")
 _check(station.next_stop.id==to,"takes intended segment "+to)
 if to==hub:
  print("Approaching hub: ",station.status.text)
  await _tap(station.map_button,"inspect moving approach")
  var live:Dictionary=station.metro_map.live
  _check(station.metro_map.visible and live.moving and live.next_station==hub and live.transfer==hub,"in motion, map marks the real interchange")
  _check(live.transfer_label.contains(other_line.name) and live.transfer_color==station.metro_map.line_info(other_line.id).color,"diagram transfer colour and name match")
  await _tap(station.metro_map.dismiss_button,"return to cabin")
  _check(station.status.text.to_lower().contains("пересад"),"notice before hub, no open diagram needed")
 _check(_open_doors(),"doors open after actual ride")
 _check(station.current_stop.id==to and station.ticket and station.boarding and game.money==17,"single ticket at "+station.current_stop.name)
 trips+=1
 if to==hub:
  _check(station.status.text.to_lower().contains("пересад"),"on-platform opportunity communicated in cabin")
  _check(station.dwell_left>8.,"time to leave train")
  print("At hub: ",station.status.text)
  await _frames()
  var tint:Color=station.metro_map.line_info(other_line.id).color
  _check(station.status.text.contains(other_line.name) and station.status.get_theme_color("font_color")==tint,"live other line and colour in cabin")
  _check(station.status.get_minimum_size().x+station.status.global_position.x<station.map_button.global_position.x,"status fits before button")
  _check(station.status.get_global_rect().end.y<=station.door_notice.global_position.y,"status stays above countdown")

func _skip()->void:
 var offer:int=station.departure_number
 _check(_wait(func():return station.departure_number!=offer,32.),"next announced service")
 _check(_open_doors(),"next service actually arrives")
 _check(station.ticket and not station.boarding and game.money==17,"waiting no re-charge")
 var crew=station.gallery.riders
 _check(crew.people.size()<=12 and crew.high_water<=12,"bounded rider pool")
 for npc in crew.people:
  if npc.state!="wait":continue
  repeated[npc.id]=int(repeated.get(npc.id,0))+1
  rider_stall=maxi(rider_stall,repeated[npc.id])

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var lines:Array=game.transit_network.lines.filter(func(a):return a.mode=="metro")
 var index:=1 if root.size.x>1000 else 0
 var first:Dictionary=lines[index]
 var second:Dictionary=lines[1-index]
 other_line=second
 for id in first.stop_ids:
  if id in second.stop_ids:hub=id
 var origin:Dictionary=game.transit_network.stop(first.stop_ids.front())
 var last:Dictionary=game.transit_network.stop(first.stop_ids.back())
 game.player.position=origin.position
 game.level.stream_at(origin.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.;game.money=25
 await _frames()
 await _tap(game.view.hud.transit_button,"entrance")
 await _frames()
 station=game.separated
 if not is_instance_valid(station) or game.mode!="station":_check(false,"real entrance starts 3D metro");quit(1);return
 _check(_walk(Vector2(0,0.)) and _walk(Vector2(-3.55,-1.23)),"walked from street to cashier")
 await _frames()
 _check(station.map_button.visible and not station.action.get_global_rect().intersects(station.map_button.get_global_rect()),"see network BEFORE spending")
 if station.map_button.visible:
  await _tap(station.map_button,"fare inspection")
  _check(station.metro_map.visible and game.money==25 and not station.ticket,"read without purchase")
  _check(not station.action.visible,"payment hidden behind diagram")
  await _tap(station.metro_map.dismiss_button,"return to cashier")
  await _frames()
 await _tap(station.action,"ticket")
 _check(_walk(Vector2(0,.1)) and _walk(Vector2(0,18.3)),"one fare, physical turnstile and escalator")
 _check(_open_doors(),"platform at home")
 _signs(last.name)
 _check(_walk(Vector2(0.,28.30)) and station.boarding,"board outbound")
 for j in range(1,first.stop_ids.size()):
  await _ride(first.stop_ids[j])
  _signs(last.name if j<first.stop_ids.size()-1 else origin.name)
 # Remain seated through terminal reversal; no UI travel shortcut.
 for j in range(first.stop_ids.size()-2,first.stop_ids.find(hub)-1,-1):
  await _ride(first.stop_ids[j])
  _signs(origin.name)
 _check(_walk(Vector2(0.,24.4)) and not station.boarding,"exit at hub on the return")
 var crowd=station.gallery.riders
 var before=[crowd.boarded,crowd.alighted]
 for i in 8:
  await _skip()
  var terminal:String=station.metro_map.live.terminal
  direction_names[terminal]=true
  _signs(terminal)
  if i%2==0:await process_frame
 print("Waited through eight services: ",direction_names,". Same platform queue ID maximum: ",rider_stall,". Boarded ",crowd.boarded-before[0]," alighted ",crowd.alighted-before[1]," peak ",crowd.high_water)
 _check(direction_names.size()==4,"both termini of both lines")
 _check(rider_stall<=3,"no passenger forgotten at repeating centre door")
 for i in 4:
  if station.metro_map.live.terminal==origin.name:break
  await _skip()
 _check(station.line.id==first.id and station.direction==-1,"find correct homebound service again")
 _check(_walk(Vector2(0.,28.3)) and station.boarding,"physically reboard after waiting")
 for j in range(first.stop_ids.find(hub)-1,-1,-1):await _ride(first.stop_ids[j])
 _check(_walk(Vector2(0.,24.7)) and _walk(Vector2(0.,15.2)) and _walk(Vector2(0.,2.7)) and _walk(Vector2(0.,-6.)),"leave train, escalator, street")
 await _frames()
 await _tap(station.action,"original city exit")
 _check(game.mode=="playing" and game.player.position.distance_to(origin.position)<90. and game.money==17,"one fare and original street location")
 game.queue_free();await process_frame
 print("Metro round trip ",trips," legs: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
