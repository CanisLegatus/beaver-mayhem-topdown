extends RefCounted
## Diplomacy dossier: select a faction, then see standing, treaties, and
## meaningful actions together. Layout reference: Civilization VI manual,
## Diplomacy with Civilizations (2K), not its visual assets.
const CREAM:=Color("efe5ce")
const MUTED:=Color("aebbb7")
const GOLD:=Color("e8bc78")
const TEAL:=Color("78c5b0")
const RED:=Color("eb9789")
const INK:=Color("162023")
const LINE:=Color("354743")
const NAME={"beaver":"Бобры","redneck":"Лесорубы","spacex":"SpaceX","outcast":"Изгои"}
const ACCENT={"beaver":Color("96cc9c"),"redneck":Color("d9a36e"),"spacex":Color("90c8ed"),"outcast":Color("c4aed9")}
const CRESTS={"beaver":"M12 30L22 18L32 25L44 11L52 17L45 31L33 41L18 41Z","redneck":"M20 43L17 39L39 15L33 10L47 10L51 22L43 19Z","spacex":"M9 34L38 19L50 17L47 24L12 41L21 33Z","outcast":"M32 10L49 22L45 36L38 36L36 44L28 44L26 36L19 36L15 22Z"}
const TREATY={"Non-Aggression":"Ненападение","Trade":"Торговля","Military Access":"Право прохода","Alliance":"Союз","Joint Operation":"Совместная операция","Ceasefire":"Перемирие"}
const ORDER=["Non-Aggression","Trade","Military Access","Alliance","Joint Operation"]
const EXPLAIN={
 "Non-Aggression":"Пакт прекращает враждебность, пока действует. Не снимает розыск.",
 "Trade":"Торговое соглашение с выбранной фракцией.",
 "Military Access":"Разрешает проход через территории фракции.",
 "Alliance":"Устанавливает союз и разрешает проход.",
 "Joint Operation":"Совместный договор даёт право прохода."
}
const FONT:=preload("res://assets/ui/front_menu/menu-text.ttf")
const BOLD:=preload("res://assets/ui/front_menu/menu-bold.ttf")

static func _plate(parent:Control,rect:Rect2,bg:Color,border:=Color.TRANSPARENT,rad:=4)->Panel:
 var p:=Panel.new()
 p.position=rect.position;p.size=rect.size;p.mouse_filter=Control.MOUSE_FILTER_IGNORE
 p.add_theme_stylebox_override("panel",_style(bg,border,rad))
 parent.add_child(p);return p

static func _style(bg:Color,border:Color,rad:=4)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(rad)
 return s

static func _text(parent:Control,txt:String,rect:Rect2,px:int=17,color:Color=CREAM,bold:=false)->Label:
 var l:=Label.new();l.position=rect.position;l.size=rect.size;l.text=txt
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 l.add_theme_font_override("font",BOLD if bold else FONT)
 l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(l);return l

static func _rule(parent:Control,at:Vector2,w:float,color:Color=LINE,h:=1.)->void:
 var r:=ColorRect.new();r.position=at;r.size=Vector2(w,h);r.color=color;r.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(r)

static func _button(parent:Control,txt:String,rect:Rect2,action:Callable,on:=false)->Button:
 var b:=Button.new();b.text=txt;b.position=rect.position;b.size=rect.size
 b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",GOLD if on else CREAM)
 for state in ["normal","hover","pressed","disabled","focus"]:
  var bg:Color={"normal":Color("2a3835") if on else Color("1e2b2c"),"hover":Color("334640"),"pressed":Color("405046"),"disabled":Color("1b2526"),"focus":Color.TRANSPARENT}[state]
  b.add_theme_stylebox_override(state,_style(bg,GOLD if state=="focus" else LINE))
 b.pressed.connect(action);parent.add_child(b);return b

static var _insignia:Dictionary={}
static func _crest(parent:Control,id:String,rect:Rect2)->void:
 if not _insignia.has(id):
  var path:String=CRESTS[id]
  var eyes:=""
  if id=="outcast":eyes='<circle cx="25" cy="27" r="3" fill="#162023"/><circle cx="39" cy="27" r="3" fill="#162023"/>'
  var color:String=ACCENT[id].to_html(false)
  var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path d="M7 8Q32 -2 57 8V30Q57 48 32 59Q7 48 7 30Z" fill="#202c2e" stroke="#%s" stroke-width="1.7"/><path d="%s" fill="#%s"/>%s</svg>'%[color,path,color,eyes]
  var image:=Image.new();image.load_svg_from_string(svg,2.)
  _insignia[id]=ImageTexture.create_from_image(image)
 var n:=TextureRect.new();n.position=rect.position;n.size=rect.size;n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 n.texture=_insignia[id];n.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(n)

static func report(s,id:String)->Dictionary:
 var own:int=0;var guards:int=0;var reserves:int=0
 for t in s.territories.values():
  if t.id!="frontier" and t.owner==id:
   own+=1;guards+=int(t.get("garrison",0))
 for o in s.operations.values():
  if o.get("faction","")==id and o.get("purpose","")=="reinforce" and o.get("status","") in ["Traveling","Stranded","Unloading"]:
   reserves+=o.get("soldiers",[]).size()
 var treaty:Dictionary=s.treaties.get(s.pair("player",id),{})
 var active:=float(treaty.get("until",0.0))>float(s.time)
 var kinds:Array=treaty.get("kinds",[treaty.get("kind","")]) if active else []
 var status:="Нейтралитет";var tint:=MUTED
 if "Alliance" in kinds:status="Союз";tint=TEAL
 elif active:status="Договор действует";tint=GOLD
 elif s.hostile("player",id):status="Враждебность";tint=RED
 return {"owns":own,"guards":guards,"reserves":reserves,"treaty":kinds,"time":maxi(0,ceili(float(treaty.get("until",0.))-float(s.time))),"status":status,"tint":tint}

static func _metric(parent:Control,x:float,label:String,value:int,lo:int,hi:int)->void:
 _text(parent,label,Rect2(x,91,178,19),16,MUTED)
 var tint:=RED if value<0 else TEAL if value>0 else MUTED
 _text(parent,"%+d"%value if lo<0 else str(value),Rect2(x,111,178,33),27,tint,true)
 _rule(parent,Vector2(x,150),164,LINE,3.)
 var zero:float=float(-lo)/float(hi-lo) if lo<0 else 0.
 var v:=clampf(float(value-lo)/float(hi-lo),0.,1.)
 _rule(parent,Vector2(x+minf(zero,v)*164.,150),absf(v-zero)*164.,tint,3.)
 if lo<0:_rule(parent,Vector2(x+82.,147),1.,MUTED,9.)

static func _open(view,id:String,subpage:bool)->void:
 view.dossier_state["faction_selected"]=id
 view.dossier_state["faction_terms"]=subpage
 view.dossier_state.erase("faction_notice")
 view.open_dossier("factions")

static func _change(view,id:String,kind:String)->void:
 var g=view.game
 if not g.can_issue_civic_orders():return
 g.strategy.state.propose(id,kind)
 view.dossier_state.erase("faction_notice")
 view.open_dossier("factions")

static func _accept(view,id:String)->void:
 var g=view.game
 if not g.can_issue_civic_orders():return
 var s=g.strategy.state
 var q:Dictionary=s.negotiations.get(id,{})
 var fee:=int(q.get("fee",0))
 if not q.is_empty() and g.money>=fee and s.accept_terms(id):
  g.money-=fee;view.dossier_state["faction_terms"]=false
  view.dossier_state["faction_notice"]="Договор подписан"
 else:view.dossier_state["faction_notice"]="Условия изменились. Запросите новое предложение."
 view.open_dossier("factions")

static func build(view,body:Control)->void:
 var g=view.game
 if g.strategy==null or g.strategy.state==null:
  _text(body,"Сведения о фракциях появятся после начала игры.",Rect2(18,15,840,44),20)
  return
 var s=g.strategy.state
 var factions:Array=s.FACTIONS.filter(func(f):return s.factions.has(f))
 if factions.is_empty():
  _text(body,"Ни одна фракция ещё не нанесена на карту.",Rect2(18,15,840,44),20)
  return
 var selected:String=view.dossier_state.get("faction_selected",factions[0])
 if selected not in factions:selected=factions[0]
 var at_terms:=bool(view.dossier_state.get("faction_terms",false))
 var can_order:bool=g.can_issue_civic_orders()
 if not can_order:at_terms=false
 var auth:=report(s,selected)
 var accent:Color=ACCENT[selected]
 _text(body,"ФРАКЦИИ",Rect2(7,1,234,25),16,MUTED,true)
 _rule(body,Vector2(244,0),1.,LINE,352)
 for i in factions.size():
  var id:String=factions[i]
  var y:=35.+i*62.
  var row:=_button(body,"",Rect2(0,y,229,56),_open.bind(view,id,false),id==selected)
  row.name="Faction_"+id
  _crest(row,id,Rect2(8,7,43,43))
  _text(row,NAME[id],Rect2(60,4,162,28),20,ACCENT[id],true)
  var row_status:Dictionary=auth if id==selected else report(s,id)
  _text(row,"К вам: "+row_status.status.to_lower(),Rect2(60,29,162,20),15,row_status.tint)
  if id==selected:_rule(row,Vector2(0,4),2.,accent,48)
 _text(body,"Окраины вне власти фракций",Rect2(7,302,229,32),15,MUTED)
 var pane:=_plate(body,Rect2(257,0,647,354),INK,LINE)
 _rule(pane,Vector2(1,1),645,accent,2.)
 if at_terms:_terms(view,pane,selected);return
 _crest(pane,selected,Rect2(13,13,57,57))
 _text(pane,NAME[selected],Rect2(81,11,312,43),32,CREAM,true)
 _text(pane,"Отношение к вам: "+auth.status.to_lower(),Rect2(82,51,306,18),17,auth.tint)
 _text(pane,"Районы %d   ·   Гарнизоны %d"%[auth.owns,auth.guards],Rect2(381,23,252,31),17,accent)
 var reserve_text:="В пути бойцов: %d"%auth.reserves if auth.reserves>0 else "Нет подкреплений в пути"
 _text(pane,reserve_text,Rect2(381,49,252,22),15,MUTED)
 _rule(pane,Vector2(16,80),615)
 _metric(pane,17,"Репутация",int(s.reputation.get(selected,0)),-100,100)
 _metric(pane,219,"Доверие",int(s.trust.get(selected,0)),0,100)
 _metric(pane,422,"Страх перед вами",int(s.fear.get(selected,0)),0,100)
 _rule(pane,Vector2(16,170),615)
 _text(pane,"ОТНОШЕНИЯ С ДРУГИМИ",Rect2(17,177,365,22),15,MUTED,true)
 var n:=0
 for other:String in factions:
  if other==selected:continue
  var x:=17.+204.*n;n+=1
  var allied:bool=s.allied(selected,other);var hostile:bool=s.hostile(selected,other)
  _text(pane,NAME[other],Rect2(x,202,191,25),17,ACCENT[other],true)
  _text(pane,"Союз" if allied else "Война" if hostile else "Перемирие" if s.pact(selected,other) else "Нейтралитет",Rect2(x,227,191,20),16,TEAL if allied else RED if hostile else MUTED)
 _rule(pane,Vector2(16,259),615)
 var active:Array=auth.treaty.map(func(k):return TREATY.get(k,k))
 var active_text:="Нет действующих соглашений" if active.is_empty() else " · ".join(active)
 var scroll:=ScrollContainer.new();scroll.position=Vector2(17,266);scroll.size=Vector2(607,39);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 pane.add_child(scroll)
 var text_label:=Label.new();text_label.text=active_text+(("  (%d:%02d)"%[int(auth.time/60),auth.time%60]) if not active.is_empty() else "")
 text_label.add_theme_font_override("font",FONT);text_label.add_theme_font_size_override("font_size",17);text_label.add_theme_color_override("font_color",GOLD if not active.is_empty() else MUTED);scroll.add_child(text_label)
 if can_order:
  _button(pane,"Переговоры",Rect2(423,302,207,44),_open.bind(view,selected,true))
  _text(pane,str(view.dossier_state.get("faction_notice","Ваши средства: $%d"%g.money)),Rect2(17,306,398,35),16,MUTED)
 else:_text(pane,"Заключить договор можно в администрации.",Rect2(17,306,610,36),17,MUTED)

static func _terms(view,pane:Control,id:String)->void:
 var g=view.game;var s=g.strategy.state
 _text(pane,"Переговоры · "+NAME[id],Rect2(17,11,610,42),27,CREAM,true)
 _rule(pane,Vector2(17,59),611)
 var q:Dictionary=s.negotiations.get(id,{})
 var current:String=q.get("kind","")
 for i in ORDER.size():
  var kind:String=ORDER[i]
  var b:=_button(pane,TREATY[kind],Rect2(17,68+i*46,234,44),_change.bind(view,id,kind),kind==current)
  b.name="Offer_"+str(i)
 _plate(pane,Rect2(264,68,366,228),Color("202e2f"),LINE)
 if current in ORDER:
  _text(pane,TREATY[current],Rect2(278,77,337,32),22,GOLD,true)
  var detail:=_text(pane,EXPLAIN[current],Rect2(278,113,332,52),16,CREAM)
  detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  _text(pane,"Цена $%d   ·   В кошельке $%d"%[int(q.fee),int(g.money)],Rect2(278,171,337,24),17,CREAM,true)
  var expired:bool=float(q.expires)<float(s.time)
  var reason:="Условия действуют до %d:%02d"%[int(q.expires/60),int(q.expires)%60]
  if expired:reason="Предложение истекло"
  elif not q.available:reason="Репутация ≥ %d, доверие ≥ 5"%int(s.AGREEMENT_MIN[current])
  elif g.money<int(q.fee):reason="Не хватает денег"
  elif q.get("coercion",false):reason="Временное перемирие под давлением"
  _text(pane,reason,Rect2(278,197,337,26),16,MUTED)
  var sign:=_button(pane,"Подписать за $%d"%int(q.fee),Rect2(278,235,338,44),_accept.bind(view,id),true)
  sign.name="SignTreaty";sign.disabled=expired or not q.available or g.money<int(q.fee)
 else:
  var prompt:=_text(pane,"Выберите договор слева. Цена и требования появятся здесь.",Rect2(278,82,329,72),20,CREAM,true)
  prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _button(pane,"К сводке",Rect2(423,303,207,44),_open.bind(view,id,false))
 _text(pane,str(view.dossier_state.get("faction_notice","Нажатие на договор не списывает деньги.")),Rect2(17,304,397,40),15,MUTED)
