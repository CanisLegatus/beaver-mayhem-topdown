extends VBoxContainer
# An optional branch on the read screen, never a lock on closing the book or on the story.
var quiz
var core
var book:String
var opener:Button
var confirm:Button
var can_confirm:Callable
var questions:VBoxContainer
var evidence:Label
func setup(c,q,id:String,can_finish:=Callable(),finish:=Callable())->void:
 core=c;quiz=q;book=id;can_confirm=can_finish
 mouse_filter=Control.MOUSE_FILTER_STOP
 set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);position=Vector2(12,9)
 opener=Button.new();opener.text="Обсудить прочитанное";add_child(opener);opener.pressed.connect(toggle)
 if finish.is_valid():
  confirm=Button.new();confirm.text="Отметить прочитанным";add_child(confirm)
  confirm.pressed.connect(func():finish.call();refresh())
 questions=VBoxContainer.new();add_child(questions);questions.hide();refresh()
func refresh()->void:
 var may_finish:bool=can_confirm.is_valid() and bool(can_confirm.call()) and not core.read_books.has(book)
 opener.visible=not quiz.offers(core,book).is_empty()
 if is_instance_valid(confirm):confirm.visible=may_finish
 visible=opener.visible or may_finish
func clear()->void:
 for child in questions.get_children():questions.remove_child(child);child.queue_free()
func toggle()->void:
 if questions.visible:questions.hide();opener.text="Обсудить прочитанное";return
 clear();opener.text="Закрыть вопросы";questions.show()
 for row in quiz.offers(core,book):
  var pick=Button.new();pick.text=row.prompt_ru;pick.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;pick.custom_minimum_size.x=270
  questions.add_child(pick);pick.pressed.connect(choose.bind(row))
func choose(row:Dictionary)->void:
 if not row in quiz.offers(core,book):return
 clear()
 for i in row.choices_ru.size():
  var b=Button.new();b.text=str(row.choices_ru[i]);b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.custom_minimum_size.x=270
  questions.add_child(b);b.pressed.connect(show_result.bind(row.id,i))
 evidence=Label.new();evidence.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;evidence.custom_minimum_size.x=270;questions.add_child(evidence)
func show_result(qid:String,i:int)->void:
 var r=quiz.answer(core,book,qid,i)
 if not r.is_empty():evidence.text=("Верно. " if r.correct else "В книге иначе. ")+str(r.evidence_ru)
