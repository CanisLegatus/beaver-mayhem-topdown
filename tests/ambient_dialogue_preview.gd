extends SceneTree
const Game=preload("res://scripts/game.gd")
const Memory=preload("res://scripts/social_dialogue/district_memory.gd")
var g
var failures:=0
var capture_dir:=""
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->void:
 print(("PASS " if ok else "FAIL ")+msg);failures+=int(not ok)
func capture(name:String):
 if capture_dir.is_empty():return
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 ck(image!=null and not image.is_empty() and image.save_png(capture_dir+"/"+name+".png")==OK,"actual screenshot "+name)
func relocate(pos:Vector2):
 g.player.position=pos;g.player.force_update_transform();g.camera.reset_smoothing();g.camera.force_update_scroll();g.level.stream_at(pos,true);g.external_action_age=0.
 for i in 10:await process_frame
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture="):capture_dir=arg.trim_prefix("--capture=")
 g=Game.new();root.add_child(g)
 while g.level==null or g.mode=="loading":await process_frame
 g.resume();g.sound.muted=true
 var crowd=g.strategy.local_crowd
 g.strategy.state.time=90.
 var region:Vector2i=g.social_dialogue.topology.center(Vector2i(1,1))
 var home:Vector2=Vector2(region)*800.+Vector2(400.,400.)
 var candidates:Array=[home]
 for person in g.level.model.investigation.people.values():
  if person.get("home_cell") is Vector2i and g.social_dialogue.topology.province(person.home_cell)=="zone-1-1" and person.get("position") is Vector2:
   candidates.append(person.position)
   if candidates.size()>24:break
 var npc:Node2D=null
 for pos in candidates:
  await relocate(pos)
  for i in 22:crowd.maintain(pos,Rect2(pos-Vector2(350,240),Vector2(700,480)))
  for row in crowd.people:
   var n:Node2D=row.actor
   if is_instance_valid(n) and not n.afraid and g.social_dialogue.topology.province(Vector2i((n.position/800.).floor()))=="zone-1-1":npc=n;break
  if is_instance_valid(npc):break
 ck(is_instance_valid(npc),"live anonymous street walker from released world")
 if not is_instance_valid(npc):quit(1);return
 var initial_registry:int=g.level.model.investigation.people.size()
 var at:Vector2=npc.position
 var foot:Vector2=at
 for k in range(12):
  var p:Vector2=at+Vector2.from_angle(k*TAU/12.)*28.
  if not g.level.blocked(p,15.) and g.line_clear(p,at):foot=p;break
 await relocate(foot)
 if not is_instance_valid(npc):ck(false,"walker retained during approach");quit(1);return
 g.player.position=npc.position+Vector2(12.,0.)
 ck(npc.case_id.is_empty() and npc.role=="passerby","not a named witness fixture")
 ck(g.talk_to(npc),"ordinary street interaction")
 await process_frame
 ck(g.social_field.opened(),"full conversation directly opens")
 if not g.social_field.opened():quit(1);return
 var panel=g.social_field.sheet
 ck(panel.current_topics.size()>=2 and panel.current_topics.has(Memory.TOPIC),"ordinary local knows more than one topic")
 ck(panel.answer.get_parsed_text().length()>12,"greeting starts conversation without selecting a topic")
 await capture("street-ambient-topics")
 panel.current_topics[Memory.TOPIC].pressed.emit();await process_frame
 ck(panel.prompt_buttons.size()==1,"extra knows two local stories, not all ten")
 var chosen:String=panel.prompt_buttons.keys()[0]
 panel.prompt_buttons[chosen].pressed.emit();await process_frame
 ck(panel.answer.get_parsed_text()==Memory.attributed(g.social_dialogue.district_rows["zone-1-1"][chosen],panel.expected_id),"correct local story attributed to actual author")
 await capture("street-ambient-story")
 ck(g.level.model.investigation.people.size()==initial_registry,"ambient talking does not add persistent actor")
 panel.back.pressed.emit();await process_frame
 ck(g.mode=="playing" and not npc.talking,"close resumes gameplay")
 print("AMBIENT_DIALOGUE failures=",failures)
 quit(int(failures>0))
