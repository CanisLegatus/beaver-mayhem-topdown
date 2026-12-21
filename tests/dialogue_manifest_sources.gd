extends SceneTree
const Game=preload("res://scripts/game.gd")
const Station=preload("res://scripts/transit/metro_station.gd")
const QUIZ_BOOKS=["b.bell","b.binding","b.ledger","b.map","b.ovenbook","b.rest"]
const LEGACY_BOOKS=["b.thimble","b.zamshel"]
const FARE_SOURCE="event/e.metro_fare"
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
 var c=g.social_dialogue
 var authored_books:Array=g.optional_social_quiz.by_book.keys()
 authored_books.sort()
 if not ck(c.replies.size()==800,"800 replies mounted through production automatic loading"):quit(1);return
 if not ck(authored_books==QUIZ_BOOKS,"exact six authored quiz book IDs; legacy reading sources excluded"):quit(1);return
 var installed_questions:Dictionary={}
 for b:String in authored_books:
  var items:Array=g.optional_social_quiz.by_book[b]
  ck(items.size()==2,"two optional questions for "+b)
  for q:Dictionary in items:
   ck(q.book_id==b and q.optional and not installed_questions.has(q.id),"distinct optional question "+str(q.id))
   installed_questions[q.id]=true
 var actual_sources:Array=c.sources.keys();actual_sources.sort()
 var expected_sources:Array=[FARE_SOURCE]
 for b:String in QUIZ_BOOKS+LEGACY_BOOKS:expected_sources.append("book/"+b+"/finish")
 expected_sources.sort()
 if not ck(installed_questions.size()==12 and actual_sources==expected_sources,"exact installed 12 questions and nine knowledge sources"):quit(1);return
 var read_sources:Dictionary={}
 var answered_questions:Dictionary={}
 for source:String in expected_sources:
  if not source.begins_with("book/"):continue
  var src:Dictionary=c.sources[source]
  var b=source.split("/")[1];var book=b.trim_prefix("b.") if b in LEGACY_BOOKS else b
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
  if ck(c.read_books.has(b) and src.grants.all(func(key):return c.known.has(key)),
   "exact source grants via real completion: "+book):read_sources[b]=true
  if b in LEGACY_BOOKS:
   ck(ui==null and not g.optional_social_quiz.by_book.has(b),"legacy source has no quiz UI: "+book)
  elif ck(is_instance_valid(ui) and ui.visible and ui.opener.is_visible_in_tree(),"new quiz opens after real completion: "+book):
   for q in g.optional_social_quiz.by_book[b]:
    var before=c.snapshot();ui.opener.pressed.emit()
    var prompt:Button=null
    for button in ui.questions.get_children():
     if button is Button and button.text==q.prompt_ru:prompt=button;break
    if not ck(is_instance_valid(prompt),"reader shows exact authored question "+str(q.id)):
     ui.opener.pressed.emit();continue
    prompt.pressed.emit()
    var i=int(q.correct_index);ui.questions.get_child((i+1)%q.choices_ru.size()).pressed.emit()
    var wrong:=ck(ui.evidence.text.begins_with("В книге иначе.") and ui.evidence.text.contains(q.evidence_ru),
     "optional wrong choice cites actual evidence "+str(q.id))
    ui.questions.get_child(i).pressed.emit()
    var right:=ck(ui.evidence.text.begins_with("Верно.") and c.snapshot()==before,
     "correct response optional, no quest reward "+str(q.id))
    if wrong and right:answered_questions[q.id]=true
    ui.opener.pressed.emit()
  r.close_reader();await process_frame;await process_frame
 var st=Station.new();st.game=g;st.line={"id":"controlled fare"};st.pose=Vector2(-3.55,-1.23)
 g.money=0;st._interact();ck(not c.known.has("k.fare_receipt"),"fare declined no lore")
 g.money=8;st._interact()
 var paid:=ck(c.known.has("k.fare_receipt") and g.money==0 and st.ticket,"actual purchase not preview grants published key")
 ck(read_sources.size()==8 and answered_questions.size()==12 and paid,"eight real reader completions, twelve answered optional questions and one real fare source")
 for spare in [st.gallery.platform,st.gallery.station_atelier.holder,st.gallery.station_art.near,st.gallery.station_art.far,st.gallery.station_art.entrance]:
  if is_instance_valid(spare) and spare.get_parent()==null:st.add_child(spare)
 st.free();g.queue_free();await process_frame;await process_frame
 print("NINE_MANIFEST_SOURCES ",passed," passed ",failed," failed: books=",read_sources.size()," visible optional quizzes=",answered_questions.size()," paid fare=",int(paid))
 quit(0 if not failed else 1)
