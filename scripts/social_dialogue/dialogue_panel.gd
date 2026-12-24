extends VBoxContainer
signal closed
signal service_requested
const WARM=Color("#f4e5c7")
const MUTED=Color("#aebbb0")
const GOLD=Color("#edc886")
const TEAL=Color("#98dacd")
const MEMORY="t.district_memory"
const RESET_NAMES={"t.start.base":"Соседи","t.start.faction":"Фракции","t.start.place":"Район","t.start.role":"Работа","t.district_memory":"Слухи","t.marketstop":"Старый рынок","t.lumberstation":"Лесопилка","t.zarech":"Заречная","t.southdepot":"Южное депо","t.lug":"Заливные луга","t.orbits":"Лукоморье","t.utes":"Утёс","t.dam":"Старая дамба","t.ford":"Серый брод","t.pine":"Pine Creek","t.ash":"Ash Creek","t.elm":"Elm Creek","t.edge":"Крайние луга","t.port":"Порт пустоши","t.courier":"«Плотина Экспресс»"}
const SPOKEN_FORMS={"t.basket":["пустую корзину","корзину"],"t.handle":["под старой оплёткой","записка"],"t.ribbon":["синюю тесёмку","тесёмку"],"t.courier":["Плотины Экспресс"]}
const ROLE_NAMES={"mechanic":"Механик","innkeeper":"Хозяин таверны","shopkeeper":"Торговец","clerk":"Служащий","guard":"Караульный","courier":"Курьер","resident":""}
var service:RefCounted
var resolve_actor:Callable
var expected_id:String
var current_topics:Dictionary={}
var prompt_buttons:Dictionary={}
var buttons:VBoxContainer
var title:Label
var reader:ScrollContainer
var transcript:VBoxContainer
var answer:RichTextLabel
var back:Button
var active_topic:String=""
var seen:Dictionary={}
var texts:=0
var follow_box:VBoxContainer
var last_reply_id:=""
var last_prompt_id:=""
var local_topics:Dictionary={}
var action:Button

static func greeting(p:Dictionary)->String:
 var variants:Array
 var place:=str(p.get("place","street"))
 var role:=str(p.get("role","resident"))
 var place_name:=str(p.get("station_name",""))
 var area:=str(p.get("district",""))
 if place=="metro":
  variants=["Привет. Тоже поезд ждёшь? Пока есть минутка, давай поговорим.","Здорово. Я тут часто бываю. Если что-то ищешь, спрашивай.","Привет. Я пока никуда не спешу. Что тебя интересует?"]
  if not place_name.is_empty():
   variants.append("Привет. Ты на станции «%s». Если не знаешь, куда дальше, спрашивай."%place_name)
 elif role in ["shopkeeper","innkeeper","clerk","guard","mechanic"]:
  match role:
   "mechanic":variants=["Привет. Руки у меня в масле, так что давай без рукопожатий. Что хотел?","Здорово. Если тебе к механику, ты по адресу. А если просто поговорить, я тоже не против."]
   "shopkeeper","innkeeper":variants=["Привет! Ты за покупками или просто поболтать?","Заходи. Если надо что-то спросить, спрашивай, я здесь."]
   "guard":variants=["Здорово. Я на дежурстве. Если тебе что-то нужно, говори.","Добрый день. Что-то случилось? Нет? Ну, тогда просто поговорим."]
   _:variants=["Привет. Подожди, отложу бумаги. Что тебя привело?","Добрый день. Если ищешь кого-то из местных, может, подскажу."]
 elif place=="interior":
  variants=["О, привет. Чего на пороге стоишь? Можешь спросить, если что нужно.","Привет. Не ждал гостей, но поговорить могу.","Здравствуй. Ты ко мне или кого-то ищешь?"]
 else:
  match p.get("faction","neutral"):
   "beaver":variants=["Здорово. По плотине уже ходил? Я там полдетства проторчал.","Привет. Всё думаю, не дойти ли до воды. Ты куда держишь путь?","О, привет. Я как раз ноги разминаю. Что хочешь узнать?"]
   "spacex":variants=["Привет. Ты на пуски хоть раз смотрел? Мне больше всего нравится тишина перед стартом.","Привет! По делам или просто смотришь, как тут живём?","Здорово. Если ищешь проход к площадке, лучше спросить, чем кружить."]
   "redneck":variants=["Здорово. Ты не с лесопилки? Да нет, обознался. Как дела?","Привет. У меня до смены ещё есть время. О чём поговорим?","Здорово. Если тут впервые, спрашивай. Сам когда-то все повороты путал."]
   "outcast":variants=["Привет. Не бойся, я просто гуляю. Ты что-то ищешь?","Здорово. Стоять посреди дороги не люблю, но поговорить могу.","О, привет. Тоже решил пройтись?"]
   _:variants=["Привет. Лица твоего не помню. Недавно здесь?","Привет. Хорошо хоть можно спокойно постоять и поговорить.","Здорово. Если ищешь кого-то, спрашивай. Может, знаю."]
  if not area.is_empty() and not area.begins_with("zone-"):
   variants.append("Привет! Ты здесь впервые? Это %s. Если что, спрашивай."%area)
 var pick:=posmod(str(p.get("id","")).hash(),variants.size())
 var line:=str(variants[pick])
 var hour:=int(p.get("hour",-1))
 if (hour>=20 or hour>=0 and hour<5) and line.begins_with("Привет."):return "Добрый вечер."+line.substr("Привет.".length())
 if hour>=5 and hour<10 and line.begins_with("Привет."):return "Доброе утро."+line.substr("Привет.".length())
 return line

static func mount_frame(mask:Control)->void:
 mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mask.anchor_top=.24;mask.offset_left=14.;mask.offset_right=-14.;mask.offset_bottom=-12.
 mask.mouse_filter=Control.MOUSE_FILTER_STOP

func setup(core:RefCounted,resolve_current:Callable,extra_action:String="")->bool:
 service=core;resolve_actor=resolve_current
 var profile=_speaker()
 if profile.is_empty():return false
 expected_id=str(profile.id)
 add_theme_constant_override("separation",10)
 if get_parent() is PanelContainer:
  get_parent().add_theme_stylebox_override("panel",_surface(Color("#192725"),Color("#4f6458"),14,14))
 var header:=HBoxContainer.new();header.add_theme_constant_override("separation",16);add_child(header)
 var who:=VBoxContainer.new();who.size_flags_horizontal=Control.SIZE_EXPAND_FILL;who.add_theme_constant_override("separation",1);header.add_child(who)
 title=_label(str(profile.get("name","Собеседник")),26,WARM);title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;who.add_child(title)
 var detail:=PackedStringArray()
 var role:=str(ROLE_NAMES.get(profile.get("role","resident"),""))
 if not role.is_empty():detail.append(role)
 var where:=str(profile.get("station_name",profile.get("district","")))
 if not where.is_empty() and not where.begins_with("zone-") and not where.begins_with("metro:"):detail.append(where)
 if not detail.is_empty():who.add_child(_label(" · ".join(detail),14,MUTED))
 back=_button("До встречи",true);back.custom_minimum_size.x=125.;header.add_child(back);back.pressed.connect(func():closed.emit())
 var line:=HSeparator.new();add_child(line)
 var columns:=HBoxContainer.new();columns.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_theme_constant_override("separation",12);add_child(columns)
 reader=_scroll();reader.name="StoryReader";reader.size_flags_horizontal=Control.SIZE_EXPAND_FILL;reader.size_flags_stretch_ratio=2.8;columns.add_child(reader)
 transcript=VBoxContainer.new();transcript.size_flags_horizontal=Control.SIZE_EXPAND_FILL;transcript.add_theme_constant_override("separation",10);reader.add_child(transcript)
 var side:=VBoxContainer.new();side.custom_minimum_size.x=184;side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side.add_theme_constant_override("separation",6);columns.add_child(side)
 side.add_child(_label("О ЧЁМ СПРОСИТЬ",12,GOLD))
 var topic_scroll:=_scroll();topic_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;side.add_child(topic_scroll)
 buttons=VBoxContainer.new();buttons.size_flags_horizontal=Control.SIZE_EXPAND_FILL;buttons.add_theme_constant_override("separation",4);topic_scroll.add_child(buttons)
 if not extra_action.is_empty():
  action=_button(extra_action,true);side.add_child(action);action.pressed.connect(func():service_requested.emit())
 _refresh(profile)
 _append("",greeting(profile),{},[])
 return true

func _label(words:String,points:int,color:Color)->Label:
 var l:=Label.new();l.text=words;l.add_theme_font_size_override("font_size",points);l.add_theme_color_override("font_color",color);return l
func _surface(fill:Color,edge:Color,rounding:int,pad:int)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=edge;s.set_border_width_all(1);s.set_corner_radius_all(rounding)
 for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:s.set_content_margin(side,pad)
 return s
func _button(words:String,accent:=false)->Button:
 var b:=Button.new();b.text=words;b.tooltip_text=words;b.clip_text=true;b.alignment=HORIZONTAL_ALIGNMENT_CENTER if accent else HORIZONTAL_ALIGNMENT_LEFT
 b.custom_minimum_size.y=44.;b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",GOLD if accent else WARM)
 b.add_theme_stylebox_override("normal",_surface(Color("#2b3930") if accent else Color("#22332e"),Color("#556455") if accent else Color("#31453c"),6,9))
 b.add_theme_stylebox_override("hover",_surface(Color("#314a3e"),Color("#648373"),6,9))
 b.add_theme_stylebox_override("pressed",_surface(Color("#354e43"),TEAL,6,9))
 return b
func _scroll()->ScrollContainer:
 var node:=ScrollContainer.new();node.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 node.mouse_filter=Control.MOUSE_FILTER_STOP;return node

func _speaker()->Dictionary:
 if not resolve_actor.is_valid():return {}
 var p=resolve_actor.call()
 if not p is Dictionary or p.is_empty() or (not expected_id.is_empty() and p.get("id","")!=expected_id):return {}
 return p
func _topic_name(row:Dictionary)->String:
 return str(RESET_NAMES.get(row.id,row.label_ru))
func _refresh(p:Dictionary)->void:
 for child in buttons.get_children():buttons.remove_child(child);child.queue_free()
 current_topics.clear()
 local_topics={}
 var area:=str(p.get("station_name",p.get("district","")))
 if str(p.get("place",""))=="metro":
  local_topics["_local.metro"]=["Метро","На переходах лучше смотреть на таблички. Поезда на соседней платформе могут идти в другую сторону."]
 elif not area.is_empty() and not area.begins_with("zone-"):
  local_topics["_local.area"]=["Район","Это %s. Если хочешь узнать, что здесь случалось, поспрашивай местных. У каждого своя версия."%area]
 var rows:Array=service.questions(p)
 for id in local_topics:
  if not rows.any(func(row):return _topic_name(row)==local_topics[id][0]):rows.push_front({"id":id,"label_ru":local_topics[id][0]})
 for row:Dictionary in rows:
  var b:=_button(_topic_name(row));buttons.add_child(b)
  if seen.has(row.id):b.add_theme_color_override("font_color",MUTED)
  current_topics[row.id]=b;b.pressed.connect(_choose.bind(str(row.id)))

func _choose(id:String)->void:
 var p:=_speaker()
 if p.is_empty() or not is_visible_in_tree() or not current_topics.has(id):return
 if local_topics.has(id):
  active_topic=id;seen[id]=true;last_reply_id=id;_refresh(p)
  _append(local_topics[id][0],local_topics[id][1],{},[]);return
 var options:Array=service.prompts(p,id)
 var selected:=""
 if not options.is_empty():
  selected=str(options[0].id)
  if id==MEMORY:
   for row in options:
    if not service.read.has(row.id):
     selected=str(row.id);break
 _speak(id,selected)

func _speak(id:String,prompt:String)->void:
 var p:=_speaker()
 if p.is_empty() or not is_visible_in_tree() or not current_topics.has(id):return
 var shown:Dictionary=service.preview(p,id,prompt)
 if shown.is_empty():return
 var before:Dictionary={}
 for row:Dictionary in service.questions(p):before[row.id]=true
 var line:=str(shown.text_ru)
 # Bind the accepted response to this exact actor, not a recently recycled nearby NPC.
 if not service.accept(p,shown):return
 active_topic=id;seen[id]=true;last_reply_id=str(shown.reply_id);last_prompt_id=prompt
 var unlocked:Dictionary={}
 var subject:=str(RESET_NAMES.get(id,service.topics.get(id,{}).get("label_ru","Как дела?")))
 for row:Dictionary in service.questions(p):
  if not before.has(row.id):unlocked[row.id]=_topic_name(row)
 var options:Array=service.prompts(p,id)
 var followups:Array=[]
 for row in options:
  if row.id==prompt:
   if id!=MEMORY:subject=str(row.label_ru)
  else:followups.append(row)
 _refresh(p)
 _append(subject,line,unlocked,followups)

func _append(subject:String,line:String,unlocked:Dictionary,followups:Array)->void:
 if is_instance_valid(follow_box):
  follow_box.get_parent().remove_child(follow_box);follow_box.queue_free();follow_box=null
 if texts>=30 and transcript.get_child_count()>1:
  var old:=transcript.get_child(1);transcript.remove_child(old);old.queue_free()
 texts+=1
 var turn:=VBoxContainer.new();turn.add_theme_constant_override("separation",6);transcript.add_child(turn)
 if not subject.is_empty():
  turn.add_child(HSeparator.new())
  var question:=_label(subject,15,GOLD);question.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;turn.add_child(question)
 answer=RichTextLabel.new();answer.fit_content=true;answer.scroll_active=false;answer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 answer.add_theme_font_size_override("normal_font_size",19);answer.add_theme_color_override("default_color",WARM)
 answer.add_theme_constant_override("line_separation",4);answer.mouse_filter=Control.MOUSE_FILTER_PASS
 answer.meta_clicked.connect(_link);turn.add_child(answer)
 _annotate(answer,line,unlocked)
 prompt_buttons.clear()
 if not followups.is_empty():
  var id:=active_topic
  follow_box=VBoxContainer.new();follow_box.add_theme_constant_override("separation",4);turn.add_child(follow_box)
  for row in followups:
   var opt:=_button(str(row.label_ru));follow_box.add_child(opt)
   prompt_buttons[row.id]=opt;opt.pressed.connect(_speak.bind(id,str(row.id)))
 if not subject.is_empty():_follow(turn)

func _follow(turn:Control)->void:
 await get_tree().process_frame
 if not is_instance_valid(turn) or not is_instance_valid(reader):return
 reader.ensure_control_visible(turn.get_child(1) if turn.get_child_count()>1 else turn)

func _link(meta:Variant)->void:
 var id:=str(meta)
 if current_topics.has(id):_choose(id)

func _annotate(target:RichTextLabel,line:String,unlocked:Dictionary)->void:
 var matches:Array=[]
 var missing:Dictionary={}
 for id in unlocked:
  var label:=str(unlocked[id])
  var clean:=label.replace("«","").replace("»","")
  var phrases:=PackedStringArray(SPOKEN_FORMS.get(id,[]))
  phrases.append_array(PackedStringArray([label,clean,clean.get_slice(":",0).strip_edges()]))
  for word in clean.split(" ",false):
   if word.length()>=6:phrases.append(word)
  var found:=false
  for phrase in phrases:
   if phrase.length()<3:continue
   var at:=line.findn(phrase)
   if at<0:continue
   var overlap:=false
   for m in matches:
    if at<m.end and at+phrase.length()>m.start:overlap=true;break
   if overlap:continue
   matches.append({"start":at,"end":at+phrase.length(),"id":id});found=true;break
  if not found:missing[id]=label
 matches.sort_custom(func(a,b):return a.start<b.start)
 var cursor:=0
 for m in matches:
  target.add_text(line.substr(cursor,m.start-cursor));_add_link(target,m.id,line.substr(m.start,m.end-m.start));cursor=m.end
 target.add_text(line.substr(cursor))
 if not missing.is_empty():
  target.add_text("\n\n")
  var first:=true
  for id in missing:
   if not first:target.add_text("  ·  ")
   first=false;_add_link(target,id,missing[id])
func _add_link(target:RichTextLabel,id:String,label:String)->void:
 target.push_meta(id,RichTextLabel.META_UNDERLINE_ALWAYS);target.push_color(TEAL);target.add_text(label);target.pop();target.pop()
