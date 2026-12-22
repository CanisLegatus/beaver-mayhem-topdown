extends SceneTree
# Native Godot dialogue test stand. Fixture NPCs are actual entries from the released case registry.
# Tests press the real field entry and the stock game's topic/prompt/pagination controls.
const Memory=preload("res://review/district_stories/local_memory.gd")
const Field=preload("res://review/district_stories/field_preview.gd")
const Cases=preload("res://scripts/investigation/case_data.gd")
class Actor extends Node2D:
 var dead:=false
 var afraid:=false
 var case_id:=""
class StageLevel extends Node:
 var model:Dictionary
class InputStub extends RefCounted:
 func reset()->void:pass
class Stage extends Node:
 var player:=Actor.new()
 var merchant:=Actor.new()
 var level:=StageLevel.new()
 var view:Dictionary
 var controls:=InputStub.new()
 var social_dialogue:=Memory.new()
 var world_seed:=60
 var mode:="greet"
 var active_portal:Dictionary={}
 func line_clear(_a:Vector2,_b:Vector2)->bool:return true # flat review stage, no colliders
var stage:=Stage.new()
var field:=Field.new()
var header:Label
var sheet_parent:Control
var roster:Array
var reports:=[]
var failures:=[]
var screenshot_mode:=false
var requested_path:=""
var sources:Dictionary
var complete:=false
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->bool:
 if not ok:failures.append(msg);printerr("FAIL "+msg)
 return ok
func parsefile(path:String)->Variant:
 var f=FileAccess.open(path,FileAccess.READ)
 return JSON.parse_string(f.get_as_text()) if f!=null else null
func activate(d:Dictionary,person_index:int=0)->void:
 field.close()
 if is_instance_valid(field.trigger):
  var old=field.trigger;if_tree_remove(old)
 var p:Dictionary=d.residents[person_index].duplicate(true)
 var home=Vector2i(p.home_cell[0],p.home_cell[1]);p.home_cell=home
 stage.level.model.investigation.districts[Vector2i(floori(home.x/2.),floori(home.y/2.))]=p.get("home_district",d.label)
 stage.level.model.investigation.people[p.id]=p
 stage.merchant.case_id=p.id;stage.merchant.position=Vector2(home)*800.+Vector2(12.,16.)
 stage.player.position=stage.merchant.position+Vector2(3.,0)
 header.text="ИСТОРИИ РАЙОНА    /    "+d.label+"    /    "+"АБВГДЕЖ".substr(int(d.x),1)+str(int(d.y)+1)+"\nBEAVER MAYHEM   ·   СТЕНД ДИАЛОГА   ·   НЕ РЕЛИЗ"
 field.offer(stage,p.id,"street")
 if not ck(is_instance_valid(field.trigger),"field.offer button "+d.district):return
 field.trigger.pressed.emit()
 ck(field.opened(),"field button opens real panel "+d.district)
func if_tree_remove(n:Node)->void:
 if n.get_parent()!=null:n.get_parent().remove_child(n)
 n.queue_free()
func ask(id:String)->bool:
 var panel=field.sheet
 if not panel.current_topics.has(Memory.TOPIC):return false
 panel.current_topics[Memory.TOPIC].pressed.emit()
 for i in 3:
  if panel.prompt_buttons.has(id):panel.prompt_buttons[id].pressed.emit();return not panel.answer.text.is_empty()
  if not is_instance_valid(panel.nav_next):return false
  panel.nav_next.pressed.emit()
 return false
func snapshot(prefix:String):
 if not screenshot_mode:return
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 if img==null or img.is_empty():ck(false,"screenshot is empty");return
 ck(img.save_png(requested_path+"/"+prefix+".png")==OK,"PNG save "+prefix)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture="):requested_path=arg.trim_prefix("--capture=");screenshot_mode=true
 var path:=OS.get_environment("BM_REVIEW_STORIES")
 if path.is_empty():path="res://review/district_stories/catalog/stories.json"
 var raw=parsefile(path)
 if not raw is Array:printerr("no review corpus: "+path);quit(2);return
 var story:Array=raw
 # Use nonshipping subset only when explicitly passed for smoke development.
 var sample_only:=not OS.get_environment("BM_REVIEW_STORIES").is_empty()
 if not sample_only and story.size()!=490:printerr("Expected 490");quit(2);return
 complete=story.size()==490
 roster=parsefile("res://review/district_stories/roster.json").districts
 var doc:Dictionary=parsefile("res://assets/dialogue/corpus.json")
 if not ck(stage.social_dialogue.install(doc,story),"load released 800 and districts"):quit(2);return
 ck(stage.social_dialogue.base.replies.size()==800,"released 800 intact")
 var cases=Cases.new()
 stage.level.model={"investigation":cases,"generation":12,"world_pack":{"layout_id":Memory.LAYOUT}}
 var canvas:=Control.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 header=Label.new();canvas.add_child(header);header.offset_left=24;header.offset_top=3;header.add_theme_font_size_override("font_size",15)
 sheet_parent=Control.new();canvas.add_child(sheet_parent);sheet_parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);sheet_parent.offset_top=54;sheet_parent.offset_left=18;sheet_parent.offset_right=-18;sheet_parent.offset_bottom=-12
 stage.view={"panel":sheet_parent}
 root.add_child(stage);stage.add_child(stage.level);stage.add_child(stage.player);stage.add_child(stage.merchant)
 var present:Dictionary=stage.social_dialogue.district_rows
 for d:Dictionary in roster:
  if not present.has(d.district):continue
  var rows:Dictionary=present[d.district]
  if not ck(rows.size()==10,"exactly ten "+d.district):continue
  activate(d)
  if field.sheet==null:continue
  var first_p:Dictionary=field.get_actor(stage,stage.merchant.case_id,"street")
  var choices:Array=stage.social_dialogue.prompts(first_p,Memory.TOPIC)
  ck(choices.size()==10,"ten exposed prompts "+d.district)
  for opt in choices:
   ck(rows.has(opt.id) and ask(opt.id),"stock two-page HUD selects "+str(opt.id))
   if rows.has(opt.id):ck(field.sheet.answer.text==Memory.SOURCE+"«"+rows[opt.id].text+"»","exact local text "+str(opt.id))
  var reply:Dictionary=stage.social_dialogue.preview(first_p,Memory.TOPIC,choices[0].id) if not choices.is_empty() else {}
  var saved_pos:Vector2=stage.merchant.position
  var next:Vector2=Vector2(47 if int(d.x)!=0 else 74,47)*800.+Vector2(10,10)
  stage.player.position=next;stage.merchant.position=next
  var visiting:Dictionary=field.get_actor(stage,stage.merchant.case_id,"street")
  ck(not visiting.is_empty() and stage.social_dialogue.prompts(visiting,Memory.TOPIC).is_empty() and not stage.social_dialogue.accept(visiting,reply),"visitor blocked including stale shown "+d.district)
  stage.player.position=saved_pos;stage.merchant.position=saved_pos
  stage.level.model.world_pack.layout_id="legacy"
  var wrong:Dictionary=field.get_actor(stage,stage.merchant.case_id,"street")
  ck(stage.social_dialogue.prompts(wrong,Memory.TOPIC).is_empty(),"wrong layout blocked")
  stage.level.model.world_pack.layout_id=Memory.LAYOUT
  activate(d,9)
  var second:Dictionary=field.get_actor(stage,stage.merchant.case_id,"street")
  ck(second.id!=first_p.id and stage.social_dialogue.prompts(second,Memory.TOPIC).size()==10,"another real resident offers list")
  ck(not stage.social_dialogue.accept(second,reply),"wrong person cannot accept stale response")
  var ordinary=stage.social_dialogue.questions(second).filter(func(r):return r.id!=Memory.TOPIC)
  ck(not ordinary.is_empty(),"original questions available")
  if not ordinary.is_empty():
   var t=ordinary.front().id;var prev=stage.social_dialogue.base.prompts(second,t)
   var pr="" if prev.is_empty() else prev.front().id
   var legacy:Dictionary=stage.social_dialogue.preview(second,t,pr)
   ck(not legacy.is_empty() and stage.social_dialogue.accept(second,legacy),"ordinary answer and original accept")
  reports.append(d.district)
 if complete:
  ck(reports.size()==49,"all districts entered in native stock UI")
  var a=present["zone-1-1"].keys();var b=present["zone-4-4"].keys()
  ck(roster[8].label==roster[32].label and not a.any(func(id):return id in b),"same Elm Grove label, disjoint IDs")
  activate(roster[8])
  var saved_local:Dictionary=field.get_actor(stage,stage.merchant.case_id,"street")
  var canonical:Dictionary=stage.level.model.investigation.people[stage.merchant.case_id]
  var other_hq=stage.social_dialogue.topology.center(Vector2i(4,4))
  var impostor:Dictionary=stage.social_dialogue.bind_local(saved_local,canonical,other_hq,Memory.LAYOUT)
  ck(not stage.social_dialogue.questions(impostor).any(func(q):return q.id==Memory.TOPIC),"movement to identically named Elm Grove blocks local knowledge")
  ck(stage.social_dialogue.preview(saved_local,Memory.TOPIC,b.front()).is_empty(),"cannot manually request other Elm Grove's prompt")
  var edge:Dictionary=stage.social_dialogue.bind_local(saved_local,canonical,Vector2i.ZERO,Memory.LAYOUT)
  ck(stage.social_dialogue.prompts(edge,Memory.TOPIC).is_empty(),"untitled outer frontier excluded")
  var dead_person=canonical.duplicate();dead_person.alive=false
  var dead_profile=stage.social_dialogue.bind_local(saved_local,dead_person,canonical.home_cell,Memory.LAYOUT)
  ck(stage.social_dialogue.prompts(dead_profile,Memory.TOPIC).is_empty(),"no testimony from dead actor")
  var extra_p=saved_local.duplicate();extra_p.id="citizen-extra-review"
  var extra_r=canonical.duplicate();extra_r.id=extra_p.id
  var crowd=stage.social_dialogue.bind_local(extra_p,extra_r,canonical.home_cell,Memory.LAYOUT)
  ck(stage.social_dialogue.prompts(crowd,Memory.TOPIC).is_empty(),"temporary crowd shape is not a registry witness")

 var before=stage.social_dialogue.snapshot()
 var restored:=Memory.new();ck(restored.install(doc,story),"restore fixture installs")
 restored.restore(before)
 ck(restored.read.size()==10*reports.size(),"read marks survive save/load")
 ck(restored.base.snapshot()==stage.social_dialogue.base.snapshot(),"legacy save facts and histories identical")
 var legacy_save:Dictionary=stage.social_dialogue.base.snapshot();restored.restore(legacy_save)
 ck(restored.read.is_empty() and restored.base.snapshot()==legacy_save,"preexisting save loads unchanged")
 restored.restore({"v":99,"test_opaque":true})
 ck(restored.snapshot()=={"v":99,"test_opaque":true},"unknown future save is opaque")
 var snaps:=[]
 for i in ([8,9,32] if complete else [25]):
  var d:Dictionary=roster[i]
  if not present.has(d.district):continue
  activate(d);var keys=present[d.district].keys()
  if not ask(keys[0]):continue
  snaps.append({"district":d.district,"npc":field.sheet.title.text,"title":present[d.district][keys[0]].title,"body":field.sheet.answer.text})
  await snapshot(d.district)
 print("STORY_STAND ",JSON.stringify({"canonical_districts_exercised":reports.size(),"stories_exercised":10*reports.size(),"complete":complete,"released_baseline_replies":stage.social_dialogue.base.replies.size(),"samples":snaps,"failures":failures}))
 field.close()
 quit(int(not failures.is_empty()))
