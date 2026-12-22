extends SceneTree
# Exercises the production game with live NPCs; never replaces a service or injects dialogue.
const Game=preload("res://scripts/game.gd")
const Memory=preload("res://scripts/social_dialogue/district_memory.gd")
var g
var failures:=[]
var screenshots:=""
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->bool:
 if not ok:failures.append(msg);printerr("FAIL "+msg)
 else:print("PASS "+msg)
 return ok
func parsefile(path:String)->Variant:
 return JSON.parse_string(FileAccess.get_file_as_string(path))
func key(k:int):
 var ev:=InputEventKey.new();ev.keycode=k;ev.pressed=true;g._input(ev)
func capture(name:String):
 if screenshots.is_empty():return
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 if img==null or img.is_empty():ck(false,"empty image "+name);return
 ck(img.save_png(screenshots+"/"+name+".png")==OK,"real frame "+name)
func relocate_player(pos:Vector2):
 # Match the game's long-distance travel camera reset. Streaming alone does NOT snap the camera:
 # world_runtime._process culls entire chunk parents outside the camera, including live NPCs.
 g.player.position=pos;g.player.force_update_transform();g.camera.force_update_transform()
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(pos,true);g.external_action_age=0.
 for i in 12:
  await process_frame
  var cell=Vector2i((pos/800.).floor())
  var chunk=g.level.loaded.get(cell)
  if i>=2 and is_instance_valid(chunk) and chunk.build_complete and chunk.is_visible_in_tree() and g.camera.get_screen_center_position().distance_to(pos)<100.:break
func at_zone(d:Dictionary):
 var id:String=d.district
 var memory=g.social_dialogue
 var candidates:Array=[]
 var center:=Vector2(d.hq_cell[0],d.hq_cell[1])*800.+Vector2(400.,400.)
 candidates.append(center)
 for row in d.residents:
  var p:Dictionary=g.level.model.investigation.people.get(row.id,{})
  if p.has("position"):candidates.append(p.position)
 # The 10 excerpt residents are not an attendance register; use the actual full live registry
 # to find currently materialized residents, independent of work shift or initial faction.
 var homes:Array=[]
 var seen:Dictionary={}
 for row in g.level.model.investigation.people.values():
  if not row.get("alive",false) or not row.get("home_cell") is Vector2i or not row.get("position") is Vector2:continue
  if memory.topology.province(row.home_cell)!=id or memory.topology.province(Vector2i((row.position/800.).floor()))!=id:continue
  var cell=Vector2i((row.position/800.).floor())
  if not seen.has(cell):homes.append(row.position);seen[cell]=true
 homes.sort_custom(func(a,b):return a.distance_squared_to(center)<b.distance_squared_to(center))
 candidates.append_array(homes.slice(0,100))
 var visited:=0;var seen_actors:=0;var visible_actors:=0;var stable_locals:=0
 var found:Node2D=null
 for pos in candidates:
  visited+=1;await relocate_player(pos)
  for c in g.level.loaded.values():
   for npc in c.npcs:
    seen_actors+=1
    if not is_instance_valid(npc) or not npc.is_visible_in_tree() or npc.is_queued_for_deletion() or npc.afraid or npc.role=="merchant":continue
    visible_actors+=1
    var person:Dictionary=g.level.model.investigation.people.get(npc.case_id,{})
    if not person.get("alive",false) or not person.get("home_cell") is Vector2i or not str(person.get("id","")).begins_with("citizen-") or str(person.id).begins_with("citizen-extra-"):continue
    if memory.topology.province(person.home_cell)!=id or memory.topology.province(Vector2i((npc.position/800.).floor()))!=id:continue
    stable_locals+=1
    for angle in range(12):
     var foot:Vector2=npc.position+Vector2.from_angle(float(angle)*TAU/12.)*28.
     if g.level.blocked(foot,15.) or not g.line_clear(foot,npc.position):continue
     g.player.position=foot
     if g.nearby_npc()==npc and not g.can_enter_home() and g.nearby_terminal()=="":found=npc;break
    if is_instance_valid(found):break
   if is_instance_valid(found):break
  if is_instance_valid(found):break
 print("SEARCH ",id," anchors=",visited," actors=",seen_actors," visible_nonmerchant=",visible_actors," local=",stable_locals," world=",g.world.visible," mode=",g.mode)
 if not ck(is_instance_valid(found),"actual physical resident + navigable standing point "+id):return
 var npc_id=found.case_id
 g.player.force_update_transform();g.camera.reset_smoothing();g.camera.force_update_scroll()
 await capture(id+"-street")
 key(KEY_E);await process_frame
 if not ck(g.mode in ["dialogue","greet","trade"] and is_instance_valid(g.social_field.trigger),"real E opens greet/trade/witness "+id):return
 g.social_field.trigger.pressed.emit();await process_frame
 if not ck(g.social_field.opened() and g.social_field.sheet.expected_id==npc_id,"real Поговорить о другом "+id):return
 var panel=g.social_field.sheet
 if not ck(panel.current_topics.has(Memory.TOPIC),"real local topic "+id):return
 panel.current_topics[Memory.TOPIC].pressed.emit()
 if not ck(is_instance_valid(panel.nav_next),"ten prompts reachable in pages "+id):return
 await capture(id+"-topics")
 panel.nav_next.pressed.emit()
 var keys=panel.prompt_buttons.keys()
 if not ck(keys.size()==2,"real page 2 has remaining two "+id):return
 panel.prompt_buttons[keys[0]].pressed.emit()
 var selected:String=keys[0]
 var chosen_titles={"zone-1-1":"Суббота по вызову","zone-2-1":"Башмак","zone-4-4":"Сдача наперёд"}
 if chosen_titles.has(id):
  # Selection test above already exercised the ninth response. Read the selected literary example.
  var candidates_by_id:Dictionary=memory.district_rows[id]
  var matches=candidates_by_id.values().filter(func(row):return row.title==chosen_titles[id])
  if not ck(matches.size()==1,"curated story exists "+id):return
  selected=matches[0].id
  panel.current_topics[Memory.TOPIC].pressed.emit()
  if not panel.prompt_buttons.has(selected):panel.nav_next.pressed.emit()
  panel.prompt_buttons[selected].pressed.emit()
 var expected:String=memory.district_rows[id][selected].text
 ck(panel.answer.text==Memory.attributed(memory.district_rows[id][selected],npc_id),"exact local line "+id)
 print("GAME_READING ",JSON.stringify({"zone":id,"person":npc_id,"name":panel.title.text,"title":memory.district_rows[id][selected].title,"body":expected}))
 await capture(id+"-answer")
 key(KEY_ESCAPE);g.resume()
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture="):screenshots=arg.trim_prefix("--capture=")
 g=Game.new();root.add_child(g)
 var timeout=Time.get_ticks_msec()+180000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<timeout:await process_frame
 if not ck(is_instance_valid(g.level) and g.level.model.world_pack!=null and g.level.model.world_pack.layout_id==Memory.LAYOUT,"normal released fixed game boot"):quit(1);return
 g.resume();g.sound.muted=true
 var memory=g.social_dialogue
 if not ck(memory.replies.size()==800 and memory.district_rows.size()==49,"shipped dialogue and stories loaded automatically"):quit(2);return
 var witness_ids:Dictionary={}
 for zone in memory.district_rows:
  for row in memory.district_rows[zone].values():
   var person:Dictionary=g.level.model.investigation.people.get(row.speaker_id,{})
   if person.get("name")!=row.speaker_name or witness_ids.has(row.speaker_id) or memory.topology.province(person.home_cell)!=zone:
    ck(false,"registry binding "+row.id);quit(2);return
   witness_ids[row.speaker_id]=true
 ck(witness_ids.size()==490,"490 named witnesses match baked map")
 for zone:String in ["zone-1-1","zone-2-1","zone-4-4"]:
  var xy=zone.split("-");var c:Vector2i=memory.topology.center(Vector2i(int(xy[1]),int(xy[2])))
  await at_zone({"district":zone,"hq_cell":[c.x,c.y],"residents":[]});if not failures.is_empty():break
 print("REAL_WORLD_STORY_GATE failures=",failures)
 quit(int(not failures.is_empty()))
