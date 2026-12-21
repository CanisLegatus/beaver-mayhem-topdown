extends SceneTree
const Game=preload("res://scripts/game.gd")
const Station=preload("res://scripts/transit/metro_station.gd")
var passed:=0
var failed:=0
func ck(value:bool,label:String)->bool:
 if value:passed+=1
 else:failed+=1;printerr("FAIL "+label)
 return value
func _initialize()->void:call_deferred("run")
func run()->void:
 var g=Game.new();root.add_child(g);await process_frame
 g.resume();g.sound.muted=true
 var doc=JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/corpus.json"))
 if not ck(g.social_dialogue.replies.size()==800 and g.optional_social_quiz.by_book.size()==8,"automatic production corpus including questions"):quit(1);return
 var c=g.social_dialogue;var count:=0;var quizcount:=0
 for src in doc.sources:
  var source:String=src.source_id
  if not source.begins_with("book/"):continue
  var b=source.split("/")[1];var book=b if not b in ["b.zamshel","b.thimble"] else b.trim_prefix("b.")
  g.inventory.take_book(book);g._open_book(book)
  var until=Time.get_ticks_msec()+15000
  while not is_instance_valid(g.book_reader) and Time.get_ticks_msec()<until:await process_frame
  if not ck(is_instance_valid(g.book_reader),"actual opening "+book):quit(1);return
  var r=g.book_reader;var ui=r.get_node_or_null("OptionalQuestions")
  ck(not c.known.has(src.grants[0]) and (ui==null or not ui.visible),"no granting on open: "+book)
  r.set_process(false);r.open_book()
  for j in 100:r._process(1./60.)
  var max_turns=80
  while (0 if r.page_index==0 else r.page_index+1)<r.pages.size()-1 and max_turns>0:
   max_turns-=1;r.request_turn(1)
   for j in 100:r._process(1./60.)
  ck(c.read_books.has(b) and c.known.has(src.grants[0]),"exact source grants via real completion: "+book)
  if ui!=null:
   for q in g.optional_social_quiz.by_book[b]:
    var before=c.snapshot();ui.opener.pressed.emit()
    for button in ui.questions.get_children():
     if button.text==q.prompt_ru:button.pressed.emit();break
    var i=int(q.correct_index);ui.questions.get_child((i+1)%q.choices_ru.size()).pressed.emit()
    ck(ui.evidence.text.begins_with("В книге иначе.") and ui.evidence.text.contains(q.evidence_ru),"optional wrong choice cites actual evidence")
    ui.questions.get_child(i).pressed.emit()
    ck(ui.evidence.text.begins_with("Верно.") and c.snapshot()==before,"correct response optional, no quest reward")
    ui.opener.pressed.emit();quizcount+=1
  r.close_reader();await process_frame;await process_frame
  count+=1
 var st=Station.new();st.game=g;st.line={"id":"controlled fare"};st.pose=Vector2(-3.55,-1.23)
 g.money=0;st._interact();ck(not c.known.has("k.fare_receipt"),"fare declined no lore")
 g.money=8;st._interact();ck(c.known.has("k.fare_receipt") and g.money==0 and st.ticket,"actual purchase not preview grants published key")
 for spare in [st.gallery.platform,st.gallery.station_atelier.holder,st.gallery.station_art.near,st.gallery.station_art.far,st.gallery.station_art.entrance]:
  if is_instance_valid(spare) and spare.get_parent()==null:st.add_child(spare)
 st.free();g.queue_free();await process_frame;await process_frame
 print("NINE_MANIFEST_SOURCES ",passed," passed ",failed," failed: books=",count," visible optional quizzes=",quizcount," paid fare=1")
 quit(0 if not failed else 1)
