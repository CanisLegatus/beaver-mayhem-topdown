extends SceneTree
const Memory=preload("res://scripts/social_dialogue/district_memory.gd")
const ReadingPanel=preload("res://scripts/social_dialogue/dialogue_panel.gd")
var errors:=[]
func ck(ok:bool,msg:String)->void:
 if not ok:errors.append(msg);printerr("FAIL "+msg)
func _initialize()->void:call_deferred("run")
func run():
 var mem:=Memory.new()
 var core=JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/corpus.json"))
 var rows=JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/district_stories.json"))
 if not mem.install(core) or not mem.install_stories(rows):printerr("Invalid shipped content");quit(2);return
 var originals=mem.snapshot()
 ck(mem.topics.size()==84 and mem.replies.size()==800 and mem.district_rows.size()==49,"80 + 4 topics, 800 ordinary answers, 49 districts")
 var longest:Dictionary=rows[0]
 for zone:String in mem.district_rows:
  var grp:Dictionary=mem.district_rows[zone]
  var xy=zone.split("-");var cell:=mem.topology.center(Vector2i(int(xy[1]),int(xy[2])))
  for r in grp.values():
   if len(r.text)>len(longest.text):longest=r
   var person={"id":r.speaker_id,"alive":true,"home_cell":cell}
   var p:=mem.bind_local({"id":r.speaker_id},person,cell,Memory.LAYOUT)
   var own:=mem.preview(p,Memory.TOPIC,r.id)
   ck(mem.prompts(p,Memory.TOPIC).size()==10 and own.text_ru==r.text and mem.accept(p,own),"own words "+r.id)
   var other_id=grp.values()[0].speaker_id if grp.values()[0].speaker_id!=r.speaker_id else grp.values()[1].speaker_id
   var other:=mem.bind_local({"id":other_id},{"id":other_id,"home_cell":cell},cell,Memory.LAYOUT)
   var quote:=mem.preview(other,Memory.TOPIC,r.id)
   ck(quote.text_ru==Memory.attributed(r,other_id) and quote.text_ru.contains(r.speaker_name) and quote.text_ru.ends_with("«"+r.text+"»") and not mem.accept(other,own),"name in secondhand quote "+r.id)
   var visitor:=mem.bind_local(p,person,Vector2i.ZERO,Memory.LAYOUT)
   ck(mem.prompts(visitor,Memory.TOPIC).is_empty() and not mem.accept(visitor,own),"no spill "+r.id)
 var read_save=mem.snapshot();mem.restore(originals);ck(mem.read.is_empty() and mem.snapshot()==originals,"old saves unchanged")
 mem.restore(read_save);ck(mem.read.size()==490 and mem.snapshot()==read_save,"490 read marks roundtrip")
 mem.restore({"v":99});ck(mem.snapshot()=={"v":99},"future saves untouched");mem.restore({})
 var p={"id":longest.speaker_id,"memory_zone":longest.district}
 root.size=Vector2i(640,360)
 var surface:=PanelContainer.new();root.add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var panel:=ReadingPanel.new();surface.add_child(panel);ck(panel.setup(mem,func():return p),"real reading panel")
 panel.current_topics[Memory.TOPIC].pressed.emit()
 if panel.last_reply_id!=longest.id:panel.prompt_buttons[longest.id].pressed.emit()
 for i in 6:await process_frame
 panel.reader.scroll_vertical=100000
 for i in 3:await process_frame
 ck(panel.answer.get_parsed_text()==longest.text and panel.reader.scroll_vertical>0 and panel.reader.scroll_vertical+panel.reader.size.y>=panel.answer.position.y+panel.answer.get_content_height()-3,"last line reachable at 640x360")
 ck(panel.back.get_global_rect().end.y<=surface.get_global_rect().end.y+1,"close visible at end")
 print("DISTRICT_STORY_CONTRACT checked=",rows.size()," failures=",errors)
 quit(int(not errors.is_empty()))
