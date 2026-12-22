extends VBoxContainer
## Child-only Control for an existing modal. Don't change game.mode, pause, or replace story actions.
signal closed
const PAGE_SIZE:=8
var topic_page:=0
var prompt_page:=0
var nav_next:Button
var nav_prev:Button
var service:RefCounted
var resolve_actor:Callable
var expected_id:String
var current_topics:Dictionary={}
var active_topic:String=""
var prompt_buttons:Dictionary={}
var buttons:VBoxContainer
var title:Label
var reader:ScrollContainer
var answer:Label
var progress:Label
var back:Button

func setup(core:RefCounted,resolve_current:Callable)->bool:
 service=core;resolve_actor=resolve_current
 var profile=_speaker()
 if profile.is_empty():return false
 expected_id=str(profile.id)
 add_theme_constant_override("separation",8)
 if get_parent() is PanelContainer:
  var surface:=StyleBoxFlat.new();surface.bg_color=Color("#172625")
  surface.border_color=Color("#53675a");surface.set_border_width_all(1)
  surface.set_corner_radius_all(12)
  for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:surface.set_content_margin(side,18.)
  get_parent().add_theme_stylebox_override("panel",surface)
 var label:=Label.new();label.text="РАЗГОВОР"
 label.add_theme_font_size_override("font_size",14)
 label.add_theme_color_override("font_color",Color("#b8cdbb"));add_child(label)
 title=Label.new();title.text=str(profile.get("name","Собеседник"))
 title.add_theme_font_size_override("font_size",28)
 title.add_theme_color_override("font_color",Color("#f5e9cf"));add_child(title)
 var scroller:=ScrollContainer.new();scroller.custom_minimum_size=Vector2(220,120);scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL;add_child(scroller)
 buttons=VBoxContainer.new();buttons.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroller.add_child(buttons)
 reader=ScrollContainer.new();reader.name="StoryReader";reader.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 reader.size_flags_vertical=Control.SIZE_EXPAND_FILL; reader.size_flags_stretch_ratio=2.6;add_child(reader);reader.hide()
 answer=Label.new();answer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 answer.add_theme_font_size_override("font_size",19)
 answer.add_theme_color_override("font_color",Color("#f5e9cf"));answer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;reader.add_child(answer)
 progress=Label.new();progress.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 progress.add_theme_font_size_override("font_size",15)
 progress.add_theme_color_override("font_color",Color("#d5be86"));add_child(progress)
 back=Button.new();back.text="Закончить разговор";add_child(back);back.pressed.connect(func():closed.emit())
 _refresh();return true

func _speaker()->Dictionary:
 if not resolve_actor.is_valid():return {}
 var p=resolve_actor.call()
 if not p is Dictionary or p.is_empty() or (not expected_id.is_empty() and p.get("id","")!=expected_id):return {}
 return p
func _clear_rows()->void:
 for child in buttons.get_children():buttons.remove_child(child);child.queue_free()
 current_topics.clear();prompt_buttons.clear();nav_prev=null;nav_next=null

func _refresh()->void:
 _clear_rows();active_topic=""
 var p:=_speaker()
 if p.is_empty():return
 _render(service.questions(p),"",topic_page)

func _render(rows:Array,topic:String,page:int)->void:
 var last:=maxi(0,ceili(float(rows.size())/PAGE_SIZE)-1);page=clampi(page,0,last)
 if topic.is_empty():topic_page=page
 else:prompt_page=page
 for index in range(page*PAGE_SIZE,mini(rows.size(),(page+1)*PAGE_SIZE)):
  var opt=rows[index];var b:=Button.new();b.text=opt.label_ru;b.alignment=HORIZONTAL_ALIGNMENT_LEFT
  b.custom_minimum_size.y=36.;b.clip_text=true;b.tooltip_text=b.text;buttons.add_child(b)
  if topic.is_empty():
   current_topics[opt.id]=b;b.pressed.connect(_choose.bind(opt.id))
  else:
   prompt_buttons[opt.id]=b;b.pressed.connect(_pick_prompt.bind(topic,opt.id))
 if page>0:
  nav_prev=Button.new();nav_prev.text="← Назад · %d/%d"%[page+1,last+1];buttons.add_child(nav_prev);nav_prev.pressed.connect(_page.bind(topic,page-1))
 if page<last:
  nav_next=Button.new();nav_next.text="Ещё → · %d/%d"%[page+1,last+1];buttons.add_child(nav_next);nav_next.pressed.connect(_page.bind(topic,page+1))
 if not topic.is_empty():
  var previous:=Button.new();previous.text="Все темы";buttons.add_child(previous);previous.pressed.connect(_refresh)
 if rows.is_empty():answer.text="Пока не о чем спросить.";reader.show()

func _page(topic:String,page:int)->void:
 var p:=_speaker()
 if p.is_empty() or not is_visible_in_tree() or active_topic!=topic:return
 var list:Array=service.questions(p) if topic.is_empty() else service.prompts(p,topic)
 _clear_rows();_render(list,topic,page)

func _choose(id:String)->void:
 var p:=_speaker()
 if p.is_empty() or not is_visible_in_tree() or not current_topics.has(id):return
 var opts:Array=service.prompts(p,id)
 if not opts.is_empty():
  _clear_rows();active_topic=id;_render(opts,id,0);return
 _speak(id,"")

func _pick_prompt(id:String,prompt:String)->void:
 if not is_visible_in_tree() or id!=active_topic or not prompt_buttons.has(prompt):return
 _speak(id,prompt)

func _speak(id:String,prompt:String)->void:
 var p:=_speaker()
 if p.is_empty():return
 var shown:Dictionary=service.preview(p,id,prompt)
 if shown.is_empty():_refresh();return
 # Only after the UI actually presents the line to the player. Never grant merely for listing candidates.
 var before:Dictionary={}
 for row:Dictionary in service.questions(p):before[row.id]=true
 answer.text=shown.text_ru;reader.show();reader.scroll_vertical=0
 if not service.accept(p,shown):answer.text="";_refresh();return
 var unlocked:=PackedStringArray()
 for row:Dictionary in service.questions(p):
  if not before.has(row.id):unlocked.append(row.label_ru)
 progress.text="Новые темы: "+", ".join(unlocked) if not unlocked.is_empty() else ""
 _refresh()
 if current_topics.has(id):current_topics[id].grab_focus()
