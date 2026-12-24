extends SceneTree
const Game=preload("res://scripts/game.gd")
const Places=preload("res://scripts/social_dialogue/placements.gd")
var g
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,msg:String)->bool:
 if ok:passed+=1;print("PASS "+msg)
 else:failed+=1;printerr("FAIL "+msg)
 return ok
func key(node,k:int)->void:
 var ev=InputEventKey.new();ev.keycode=k;ev.pressed=true
 node._input(ev)
func feet(a:Vector2,b:Vector2)->PackedVector2Array:
 var cell=14.0
 var box=Rect2(a,Vector2.ZERO).expand(b).grow(240.)
 var mn:=Vector2i((box.position/cell).floor());var mx:=Vector2i((box.end/cell).ceil())
 var grid=AStarGrid2D.new();grid.region=Rect2i(mn,mx-mn+Vector2i.ONE);grid.cell_size=Vector2.ONE*cell
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER;grid.update()
 for y in range(mn.y,mx.y+1):
  for x in range(mn.x,mx.x+1):
   if g.level.blocked(Vector2(x,y)*cell,22.):grid.set_point_solid(Vector2i(x,y))
 var src=[]
 var dst=[]
 for j in range(-5,6):
  for i in range(-5,6):
   var u:=Vector2i((a/cell).round())+Vector2i(i,j)
   var v:=Vector2i((b/cell).round())+Vector2i(i,j)
   var pos=Vector2(u)*cell
   if not grid.is_point_solid(u) and pos.distance_to(a)<=73. and g.line_clear(pos,a):src.append([pos.distance_squared_to(a),u])
   if not grid.is_point_solid(v) and g._door_pursuit_segment(Vector2(v)*cell,b,15.):dst.append([(Vector2(v)*cell).distance_squared_to(b),v])
 src.sort();dst.sort()
 var best=PackedVector2Array();var bestlen=INF
 for r in src.slice(0,6):
  for t in dst.slice(0,4):
   var path=grid.get_point_path(r[1],t[1])
   if path.is_empty():continue
   path.append(b)
   if path.size()<bestlen:
    bestlen=path.size();best=path
 return best

func ask(panel,topic:String,prompt:String)->bool:
 if not panel.current_topics.has(topic):return false
 panel.current_topics[topic].pressed.emit()
 if panel.prompt_buttons.has(prompt):panel.prompt_buttons[prompt].pressed.emit();return true
 return panel.last_prompt_id==prompt
func standing(x:Vector2)->void:
 g.player.position=x;g.level.stream_at(x,true);g.external_action_age=0.0;await process_frame
func native_street(p:Dictionary)->void:
 var id:String=p.id
 await standing(Vector2(p.at)+Vector2(3,0))
 await create_timer(.40).timeout
 var actor=g.social_cast.live.get(id)
 var pstart:Vector2=g.player.position
 var nearest=g.nearby_npc()
 if not is_instance_valid(actor) or nearest!=actor:
  print("STREET_TRACE ",id," cast=",is_instance_valid(actor)," blocked=",g.level.blocked(p.at,16.)," first_nearest=",nearest.case_id if is_instance_valid(nearest) else "none"," trade=",g._is_fair_vendor(nearest) if is_instance_valid(nearest) else false," at=",pstart)
 if is_instance_valid(actor) and nearest!=actor:
  var matched=false
  for rr in [18.,30.,47.,62.,76.]:
   for i in 12:
    var target:Vector2=p.at+Vector2.from_angle(float(i)*TAU/12.)*rr
    if g.level.blocked(target,15.) or not g._door_pursuit_segment(p.at,target,15.):continue
    g.player.position=target
    if g.nearby_npc()==actor:
     print("NORMAL_NAV_POSITION ",id," at=",target)
     matched=true;break
   if matched:break
 if not ck(is_instance_valid(actor) and actor.get_meta("person_id",id)==id and g.nearby_npc()==actor,"stream + native nearest "+id):return
 ck(not g.level.model.investigation.people.has(id),"not replacing case NPC "+id)
 var cv=actor.get_children().filter(func(o):return o is Sprite2D and o.texture!=null)
 ck(cv.size()==1,"physical sprite "+id)
 key(g,KEY_E)
 if not ck(g.social_field.opened() and g.social_field.sheet.expected_id==id,"real E opens "+id):return
 var panel=g.social_field.sheet
 g.view.refresh_values();ck(not g.view.hud.visible,"HUD does not obscure the dialogue "+id)
 if id=="dialogue.courier.savva":
  ck(ask(panel,"t.basket","p.basket.2") and panel.answer.get_parsed_text().contains("тесём"),"Savva is materially reachable, says his own version")
  ck(g.social_dialogue.known.has("k.blue_tie") and g.social_dialogue.known.has("k.wet_note"),"two physically sourced independent facts")
  ck(ask(panel,"t.basket","p.basket.5") and panel.answer.get_parsed_text().contains("Дуни"),"both independent facts now permit Savva corroboration")
 ck(panel.current_topics.size()>0,"has ordinary topics "+id)
 key(g,KEY_ESCAPE)
 ck(not g.social_field.opened() and g.mode=="playing","Back retains field "+id)
 g.view.refresh_values();ck(g.view.hud.visible,"HUD returns with the previous field controls "+id)
func snap(name:String):
 var flags=Array(OS.get_cmdline_user_args()).filter(func(x):return x.begins_with("--capture="))
 if flags.is_empty() or DisplayServer.get_name()=="headless":return
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 ck(image!=null and not image.is_empty() and image.save_png(flags[0].trim_prefix("--capture=")+"/"+name+".png")==OK,"real frame "+name)
func run()->void:
 g=Game.new();root.add_child(g)
 var timeout=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<timeout:await process_frame
 if not ck(is_instance_valid(g.level) and Places.supported(g),"real fixed world compatible"):quit(1);return
 g.resume();g.sound.muted=true
 ck(g.social_dialogue.replies.size()==800 and g.social_personas.size()==10,"production autoload 800 & 10")
 var d=g.transit_network.stop("metro:zone-3-3")
 var live_forensics:Dictionary=Places.by_id("dialogue.courier.savva")
 await standing(live_forensics.at)
 for p in [Vector2(103306,103404),Vector2(103306,103424),Vector2(103306,103445),Vector2(103414,103440)]:
  print("SITE_PROBE ",p," r16=",g.level.blocked(p,16.)," r22=",g.level.blocked(p,22.)," approach_walk=",g._door_pursuit_segment(Vector2(103360,103390),p,15.))
 await standing(d.street_entrance)
 g.open_transit("metro:"+str(d.id));await process_frame
 if not ck(g.mode=="station" and is_instance_valid(g.separated),"normal metro door"):quit(1);return
 var st=g.separated
 ck(not st.station_resident.near(st),"no remote conversation from spawn")
 st.pose=Vector2(2.85,-3.38);st.yaw=PI;st._advance(0.0);st._feedback()
 if not ck(st.field_action_text().contains("Дуня"),"real metro HUD touch"):quit(1);return
 st.interact()
 if not ck(st.station_resident.opened() and st.station_resident.sheet.expected_id==Places.DUNYA,"Dunya is distinct and physically reachable"):quit(1);return
 var sh=st.station_resident.sheet
 await snap("metro-greeting")
 ck(sh.answer.get_parsed_text().length()>12 and not sh.current_topics.has("t.basket"),"immediate greeting, secret topic hidden")
 ck(ask(sh,"t.start.base","p.basket.1") and sh.answer.get_parsed_text().contains("к югу"),"true intro gives navigation clue")
 ck(sh.current_topics.has("t.basket") and sh.transcript.get_child_count()>=2,"specific topic disclosed and greeting kept")
 await snap("metro-learned-topic")
 sh.answer.meta_clicked.emit("t.basket")
 ck(sh.active_topic=="t.basket","inline keyword asks directly")
 ck(ask(sh,"t.basket","p.basket.2") and sh.answer.get_parsed_text().contains("записка"),"native Dunya sees note")
 ck(g.social_dialogue.known.has("k.wet_note") and not g.social_dialogue.known.has("k.blue_tie"),"Dunya does not invent Savva knowledge")
 st.cancel();ck(not st.station_resident.opened(),"metro Back closes dialogue only")
 g._close_separate();await process_frame
 var exit_at:Vector2=d.street_entrance
 var live_target:Vector2=Places.by_id("dialogue.courier.savva").at
 await standing(exit_at.lerp(live_target,.50))
 var arrive=feet(exit_at,live_target)
 var valid_start=not arrive.is_empty() and g.transit_network.near_entry(arrive[0],85.,"metro").get("id","")==d.id
 var leg:bool=not arrive.is_empty() and not g.level.blocked(exit_at,15.) and g._door_pursuit_segment(exit_at,arrive[0],15.)
 print("NATIVE_BRIDGE entrance=",exit_at," exact_start=",arrive[0] if not arrive.is_empty() else Vector2.INF," extends_to_raw_entrance=",leg," raw_blocked=",g.level.blocked(exit_at,15.)," native_exit_within_entry_range=",valid_start)
 ck(valid_start,"same metro native entrance and a continuous path to Savva")
 if valid_start:
  for i in range(1,arrive.size()):
   if not g._door_pursuit_segment(arrive[i-1],arrive[i],15.):ck(false,"failed bridge segment "+str(i));break
 for p in Places.SITES:
  if p.place=="street":await native_street(p)
 var portal=g.building_portals.resolve(g.level,"building-75-100-0")
 var raw=g.building_portals.at("building-75-100-0")
 await standing(raw.approach)
 ck(not g.social_cast.live.has("dialogue.clerk.nina"),"no shadow Nina outside shop")
 g.enter_building();await process_frame
 if not ck(g.mode=="building" and g.active_portal.id=="building-75-100-0","ordinary shop door admits Nina visit"):quit(1);return
 var room=g.separated
 var id="dialogue.clerk.nina"
 var rows=room.people.filter(func(r):return r.id==id)
 if not ck(rows.size()==1 and room.person_slots.has(id),"exactly one Nina inside usual occupants"):quit(1);return
 var xy:Vector2=room._centre(room.plan.anchors[room.person_slots[id]]);var spotted=false
 var room_offsets:Array[Vector2]=[]
 for radius in [4.,11.,20.,28.,40.,55.]:
  for i in 16:room_offsets.append(Vector2.from_angle(float(i)*TAU/16.)*radius)
 for offset in room_offsets:
  room.avatar=xy+offset
  if room.can_talk_to(id) and room.person_nearby().get("resident","")==id and room._clear(room.avatar):spotted=true;break
 if not ck(spotted,"real interior geometry lets player speak to Nina"):quit(1);return
 await process_frame
 var hud=g.view.hud
 var button=hud.building_button if hud.building_button.visible else hud.interact
 var title:String=button.text
 ck(title.contains("Нина"),"visible native interior talk button: "+title)
 var tap=InputEventMouseButton.new();tap.position=button.get_global_rect().get_center();tap.button_index=MOUSE_BUTTON_LEFT;tap.pressed=true
 var grabbed:bool=hud.handle_context_mouse(tap);tap.pressed=false
 var released:bool=hud.handle_context_mouse(tap)
 if not ck(grabbed and released and room.speaking_to==id and is_instance_valid(g.social_field.trigger),"native indoor context press+release preserves store service"):quit(1);return
 g.social_field.trigger.pressed.emit()
 ck(g.social_field.opened() and g.social_field.sheet.expected_id==id,"ordinary room HUD offers Nina topics")
 await snap("shop-conversation")
 ck(not g.social_dialogue.known.has("k.clue_document"),"obsolete street clue never involved")
 key(g,KEY_ESCAPE);ck(g.mode=="building" and not g.social_field.opened(),"Back returns to shop only")
 g._close_separate();await process_frame
 print("TEN CAST CHECKS ",passed," passed ",failed," failed.")
 g.queue_free();await process_frame;await process_frame;quit(0 if not failed else 1)
