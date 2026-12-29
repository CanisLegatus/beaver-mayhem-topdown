extends Control
const Style=preload("res://scripts/systems/service_menu_style.gd")
const Manuals=preload("res://scripts/jobs/manual.gd")
const GuardWarm=preload("res://scripts/jobs/guard_shift_warm.gd")
const GuardTable=preload("res://scripts/jobs/freecell_table.gd")
const C=preload("res://scripts/jobs/catalog.gd")
const Craft=preload("res://scripts/jobs/craft.gd")
const CourierGuidance=preload("res://scripts/jobs/courier_guidance.gd")
const Services=preload("res://scripts/jobs/services.gd")
const Yard=preload("res://scripts/jobs/yard.gd")
const Emblem=preload("res://scripts/jobs/emblem.gd")
const FACES={"courier":25,"clerk":17,"loader":8,"picker":22,"sorter":6,"saw":13,
 "dispatch":20,"fish":1,"baker":24,"surveyor":27,"cleaner":26,"farmer":4,"plumber":19,
 "radio":15,"electrician":10,"guard":16}
const L=preload("res://scripts/jobs/retail_ledger.gd")
const M=preload("res://scripts/jobs/market.gd")
const Depot=preload("res://scripts/jobs/warehouse.gd")
const Shop=preload("res://scripts/jobs/shop.gd")
const PAPER=Color("efe5ce")
const JADE=Color("78c5b0")
const GOLD=Color("e8bc78")
const MUTED=Color("a8b7b1")
var board
var page=""
var content:Control
var scene
var accepting=true
var activity_clock=0.0
var manual
var bookmarks={}
var paused_players=[]
var ticker
var suspension_pending:=false
var disposable_shift:=false
# Isolated gameplay currency, never written to the campaign or its saves.
var test_guard_wallet:=50
var guard_lab_diagnostics:=false

func _ready()->void:
 size=Vector2(960,540)
 mouse_filter=Control.MOUSE_FILTER_STOP

func _notification(what:int)->void:
 if not is_inside_tree() or page!="shift" or is_instance_valid(manual):return
 if what not in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] or suspension_pending or board._guard_morning():return
 # Pause immediately but rebuild the panel only after the scene-wide
 # notification has released the node list. PAUSED can follow FOCUS_OUT.
 suspension_pending=true
 process_mode=Node.PROCESS_MODE_DISABLED
 _suspend_later.call_deferred()

func _suspend_later()->void:
 suspension_pending=false
 if not is_inside_tree() or is_queued_for_deletion() or is_instance_valid(manual):return
 if page=="shift" and not board.contract.is_empty() and not board._guard_morning():summary()
 process_mode=Node.PROCESS_MODE_INHERIT

func _process(dt:float)->void:
 if page!="shift" or board.contract.is_empty() or not is_instance_valid(ticker):return
 var a=board.contract
 if a.id=="radio":Services._radio_tick(a.shift,dt);return
 if a.id not in ["baker","fish","sorter"]:return
 if a.id in Yard.KEYS:Yard.tick(a.id,a.shift,dt)
 elif a.id in Craft.KEYS:Craft.tick(a.id,a.shift,dt)
 activity_clock+=dt
 if activity_clock>=.033:
  queue_redraw()
  ticker.text=a.shift.note
  activity_clock=0.0

func _draw()->void:
 if page!="shift" or board.contract.is_empty():return
 var a=board.contract
 if a.id in Yard.KEYS:Yard.animate(a.id,a.shift,self)
 elif a.id in Craft.KEYS:Craft.animate(a.id,a.shift,self)

func _input(e:InputEvent)->void:
 if not is_visible_in_tree() or not accepting:return
 if e is InputEventKey and e.pressed and not e.echo and page=="shift" and board.contract.get("id")=="loader":
  var key=[KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_Z].find(e.keycode)
  if key<0:key=[KEY_A,KEY_W,KEY_D,KEY_S].find(e.keycode)
  if key>=0:
   get_viewport().set_input_as_handled();board.move_box(key)

func tile(x,y,w,h,tint)->void:
 var r=ColorRect.new();r.position=Vector2(x,y);r.size=Vector2(w,h);r.color=Color(tint)
 r.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(r)

func word(x,y,w,h,text,fs=18,tint=PAPER)->Label:
 var l=Label.new();l.position=Vector2(x,y);l.size=Vector2(w,h);l.text=text
 l.add_theme_color_override("font_color",tint);l.add_theme_font_size_override("font_size",fs)
 l.add_theme_font_override("font",Style.TITLE if fs>=22 else Style.TEXT)
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(l);return l

func button(x,y,w,text,fn:Callable,active=true,h=50)->Button:
 var b=Button.new();b.text=text;b.position=Vector2(x,y);b.size=Vector2(w,h)
 Style.action(b)
 b.disabled=not active
 if fn.get_method()==&"action":b.set_meta("shift_action",fn.get_bound_arguments()[0])
 b.pressed.connect(func():
  if b.is_inside_tree() and not b.disabled:
   board.game.sound.play_sfx("ui");fn.call())
 content.add_child(b);return b

func art(x,y,w,h,path)->void:
 board.game.view.art(content,path,Vector2(x,y),Vector2(w,h))

func frame(key:String,title:String)->void:
 if is_instance_valid(content) and content is GuardTable and is_instance_valid(content.tea):content.tea.save_serving()
 page=key;ticker=null;queue_redraw()
 if is_instance_valid(content):remove_child(content);content.queue_free()
 if page!="shift" and is_instance_valid(scene):remove_child(scene);scene.queue_free();scene=null
 content=Control.new();content.size=size;content.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(content)
 tile(0,0,960,3,"e8bc78")
 var with_book=key in ["detail","shift","summary","manifest"]
 var title_label=word(24,12,402 if with_book else 644,50,title,22 if with_book else 28)
 title_label.clip_text=true
 if key in ["shift","summary","manifest"]:button(440,12,116,"Книга",open_manual.bind(board.contract.id))
 var back_caption:="К смене" if key in ["shift","manifest"] else ("В будку" if board.guard_room!="" else "На улицу")
 if disposable_shift:back_caption="К тестам"
 button(758,12,178,back_caption,board.back)
 tile(24,73,912,1,"455c58")

func list_jobs(p:Dictionary)->void:
 var offers=board.vacancies() if p.is_empty() else {}
 var ids=board.hiring if p.is_empty() else board.jobs_here(p)
 frame("list","Биржа труда" if p.is_empty() else p.label+" • вакансии")
 Style.label(content,"ВАКАНСИЯ",Rect2(28,85,380,28),16,Style.MUTED,true)
 Style.label(content,"ОПЛАТА ЗА СМЕНУ",Rect2(540,85,192,28),16,Style.MUTED,true)
 var scroll:=ScrollContainer.new()
 scroll.name="VacancyList";scroll.position=Vector2(24,116);scroll.size=Vector2(714,343)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.scroll_deadzone=12;scroll.follow_focus=true;content.add_child(scroll)
 var list:=VBoxContainer.new()
 list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 list.add_theme_constant_override("separation",5);scroll.add_child(list)
 var active=0
 for id:String in ids:
  var place:Dictionary=offers.get(id,{}) if p.is_empty() else p
  var local:bool=board.at_site(place)
  var available:=not place.is_empty()
  if available:active+=1
  var row:=Button.new()
  row.name="Vacancy_"+id;row.set_meta("job_id",id)
  row.accessibility_name=C.title(id);row.tooltip_text=C.PITCH.get(id,C.employer(id))
  row.custom_minimum_size=Vector2(0,64)
  Style.action(row)
  if local:row.add_theme_stylebox_override("normal",Style.box(Color("223731"),Style.TEAL,true))
  list.add_child(row)
  var pin=Emblem.new();pin.setup(id,C.LIST.keys().find(id))
  pin.position=Vector2(8,8);row.add_child(pin)
  Style.label(row,C.title(id),Rect2(66,6,470,27),20,Style.PAPER,true)
  var commute:String="На месте" if local else ("Закрыто" if not available else "%d м"%ceili(board.distance(place)/board.UNITS_PER_METRE))
  var metro:String=board.metro_caption(place)
  var station:=Style.label(row,metro,Rect2(66,33,327,26),16,Style.TEAL)
  if not metro.is_empty():
   station.set_meta("metro_for",id);station.set_meta("metro_id",board.nearest_metro(place).id)
  Style.label(row,commute,Rect2(401,33,108,26),16,Style.TEAL if local else Style.MUTED)
  Style.label(row,"до $%d"%C.wage(id),Rect2(516,13,153,39),18,Style.AMBER,true)
  row.pressed.connect(func():board.game.sound.play_sfx("ui");detail(id,place))
 Style.line(content,Rect2(752,91,1,374))
 Style.label(content,"ОТКРЫТО СЕЙЧАС",Rect2(768,92,166,30),16,Style.TEAL,true)
 Style.label(content,"%d из %d"%[active,ids.size()],Rect2(768,126,166,54),31,Style.PAPER,true)
 word(768,191,165,146,"Открой вакансию, чтобы узнать условия и проложить маршрут. Смена начинается у работодателя.",16,MUTED)
 if ids.is_empty():
  word(39,112,670,86,"Здесь сейчас не нанимают. Посмотри вакансии по городу.",18,MUTED)
 if not p.is_empty():button(24,472,232,"Все вакансии",list_jobs.bind({}))
 word(345,470,590,50,board.last_receipt,18,JADE)

func preview(id:String,local:Dictionary)->void:
 var at=local
 if at.is_empty():at=board.nearest(id,board.game.player.position)
 detail(id,at)

func address(p:Dictionary)->String:
 if p.is_empty():return "Сейчас закрыто • проверь часы работы"
 var metro:String=board.metro_caption(p)
 var line:="%s  ·  %d м"%[p.label,ceili(board.distance(p)/board.UNITS_PER_METRE)]
 return line if metro.is_empty() else line+"\n"+metro

func best_score(level:int)->String:
 var record=board.records.get(level,[])
 return "Рекорда пока нет" if record.is_empty() else "%s · %d толч. / %d х."%[["","Бронза","Серебро","Золото"][record[2]],record[0],record[1]]

func detail(id:String,p:Dictionary,message="",level:int=-1)->void:
 if id not in board.hiring:return
 frame("detail",C.title(id))
 button(440,12,122,"Книга",open_manual.bind(id))
 tile(24,94,260,344,"183638")
 if id=="loader":
  level=board.last_level() if level<0 else clampi(level,0,board.last_level())
  var s=Depot.build(0,level)
  art(48,100,206,182,"res://assets/family/portraits/%02d.png"%FACES[id])
  word(34,281,240,32,"Рампа  %02d / %d   ·   %s"%[level+1,Depot.COUNT,["","Старт","Опыт","Профи"][s.rank]],17,JADE)
  word(34,313,240,43,best_score(level),15,GOLD)
  button(34,369,106,"Назад",detail.bind(id,p,"",level-1),level>0)
  button(152,369,115,"Дальше",detail.bind(id,p,"",level+1),level<board.last_level())
 else:art(34,110,238,294,"res://assets/family/portraits/%02d.png"%[FACES[id]])
 word(312,88,610,44,C.employer(id),23,GOLD)
 word(312,140,620,55,address(p),19,JADE)
 word(312,205,600,108,C.LIST[id][4],20)
 word(312,320,594,52,"До $%d  •  завершено смен: %d"%[C.wage(id),board.completed.get(id,0)],18,GOLD)
 word(312,372,624,65,message if message!="" else "Закрыто или нет доступа. Можно выбрать другую работу." if p.is_empty() else "Найм у входа. За незавершённую смену не платят.",16,MUTED)
 if board.guard_room=="":button(24,464,256,"Все вакансии",list_jobs.bind({}))
 if board.guard_room=="" and not board.offer.is_empty():button(300,464,248,"Снять метку",board.abandon)
 if p.is_empty():button(612,464,324,"Искать заново",preview.bind(id,{}))
 elif board.at_site(p):button(612,464,324,"Забрать посылки" if id=="courier" else "Пройти на пост" if id=="guard" else "Начать смену",board.sign_up.bind(id,p.id,level))
 else:button(612,464,324,"Показать направление",board.select.bind(id,p.id))

func summary()->void:
 var a=board.contract
 frame("summary","Смена №%d • %s"%[a.number,C.title(a.id)])
 var target=board.resolve(board.destination())
 word(30,102,890,58,C.employer(a.id)+"  /  "+address(target),22,GOLD)
 word(30,167,860,100,C.LIST[a.id][4],20)
 var pause_tip="Смена на паузе. Сохранить игру можно на улице. Незавершённую работу не оплатят."
 if a.id=="guard":
  pause_tip="Часы в будке стоят при открытой сводке. После 09:00 отметься на терминале: $50, премии и карты, минус ⅙ за каждый мешок." if a.shift.night.has("payroll") else "Часы в будке стоят при открытой сводке. Оплата за собранные карты, минус $20 за каждый унесённый мешок."
 if a.id=="clerk":pause_tip="Продолжить смену можно у этого входа. Заказы, оснащение и остатки сохранятся даже при отмене смены."
 word(30,279,860,104,pause_tip,18,MUTED)
 button(24,452,230,"Бросить смену",confirm_cancel)
 if a.id=="courier":button(606,452,330,"Накладная",manifest)
 elif board.at_site(target):button(606,452,330,"Продолжить",shift)
 else:button(606,452,330,"Вернуться на улицу",board.leave)

func confirm_cancel()->void:
 frame("cancel","Прервать смену без оплаты?")
 word(30,154,864,96,"Незавершённый заказ вернётся работодателю. Продолжить эту смену будет нельзя.",22,MUTED)
 button(28,390,300,"Продолжить работу",summary)
 button(590,390,336,"Вернуть заказ и уйти",board.abandon)

func manifest(message="")->void:
 var state:Dictionary=board.contract.shift
 var intro:bool=state.get("intro",true)
 frame("manifest","Накладная  /  Плотина Экспресс")
 word(24,73,900,24,"ПЕРВАЯ СМЕНА · Сравни сроки, выбери адрес и дойди до двери." if intro else "МАРШРУТ · Сначала срочные. За каждую своевременную доставку есть премия.",16,MUTED)
 var chosen:Dictionary=state.orders[state.target]
 var target:Dictionary=board.resolve(chosen.site)
 var here:bool=board.at_site(target) and board.courier_address_problem(chosen.site).is_empty()
 var problem:String=board.courier_address_problem(chosen.site)
 var selected_route:Dictionary={}
 for i in range(state.orders.size()):
  var order:Dictionary=state.orders[i]
  var live:Dictionary=board.resolve(order.site)
  var why:String=board.courier_address_problem(order.site)
  var leg:Dictionary={}
  if not order.delivered and not live.is_empty() and why.is_empty():
   # Only the selected row owns the live HUD cache. Other rows are estimates.
   leg=board.courier_route(live) if i==state.target else board.Courier.route(board,board.game.player.position,live.approach)
  if i==state.target:selected_route=leg
  var x:int=24+462*(i%2)
  var y:int=105+136*int(i/2)
  tile(x,y,450,125,"1c443e" if i==state.target else "132f33")
  art(x+4,y+2,74,116,"res://assets/family/portraits/%02d.png"%C.PORTRAITS[order.person])
  var priority:int=order.get("priority",i)
  var tag:String=["СРОЧНО","ОБЫЧНО","ГИБКО"][clampi(priority,0,2)]
  word(x+82,y+6,358,25,"%s • %s • %s"%[tag,C.NAMES[order.person],C.CARGO[order.cargo]],17,GOLD if priority==0 else PAPER)
  var text_line:String=why if not why.is_empty() else str(live.get("label",""))
  if not leg.is_empty():text_line+=(" · ~%d м, пешком" if leg.get("partial",false) else " · %d м по пути")%ceili(float(leg.length)/board.UNITS_PER_METRE)
  elif why.is_empty() and not order.delivered and not board.at_site(live):text_line+=" · нет прохода"
  word(x+82,y+32,358,25,text_line,15,MUTED)
  var estimate:=CourierGuidance.estimate(board.game.player.position,leg,order.deadline,board.game.elapsed,why.is_empty() and board.at_site(live))
  var status:String="Доставлено" if order.delivered else CourierGuidance.card_clock(estimate)
  if estimate.left>=0 and int(order.get("bonus",0))>0 and not order.delivered:status+=" · +$%d"%int(order.bonus)
  if estimate.left<0 and not order.delivered:status+=" · −$%d"%int(order.get("late_fee",16))
  word(x+82,y+57,358,21,status,14,JADE if order.delivered or (estimate.can_estimate and estimate.margin>=0) else GOLD)
  if not order.delivered:
   button(x+83,y+79,355,"Идти к получателю" if i==state.target else "Выбрать адрес",board.choose.bind(i),true,44)
 var s_notice:String="Активный адрес подсвечен. У двери открой сумку." if not here else "У двери %s. Проверь имя и содержимое."%C.NAMES[chosen.person]
 if not problem.is_empty():s_notice=problem+". Можно выбрать другой заказ или заменить получателя."
 elif not here and selected_route.is_empty():s_notice="Безопасный путь не найден. Доступна замена получателя."
 word(24,382,900,37,message if not message.is_empty() else s_notice,16,GOLD)
 if here:
  button(24,428,442,"Передать: "+C.CARGO[chosen.cargo],board.post.bind(state.target),true,51)
 elif not problem.is_empty() or selected_route.is_empty():
  button(24,428,442,"Запросить другой адрес",board.relocate,true,51)
 else:button(24,428,442,"На улицу • выбранный адрес",board.leave,true,51)
 button(490,428,438,"Сводка смены",summary,true,51)

func shift(message="")->void:
 var a=board.contract
 if a.id=="guard":
  page="shift";ticker=null
  if is_instance_valid(content):remove_child(content);content.queue_free()
  content=GuardTable.new();content.lab_durak_diagnostics=guard_lab_diagnostics;add_child(content)
  var shift_table:Control=content
  if board.game.has_method("begin_guard_world_isolation"):board.game.begin_guard_world_isolation(content)
  var shift_night:Dictionary=a.shift.night
  content.durak_wallet.assign([
   func():return test_guard_wallet if disposable_shift else board.game.money,
   func(delta:int)->bool:
    if page!="shift" or content!=shift_table or board.game.mode!="jobs" or board.contract.get("id")!="guard":return false
    if not is_same(board.contract.shift.night,shift_night) or shift_night.finished:return false
    if disposable_shift:
     if test_guard_wallet+delta<0:return false
     test_guard_wallet+=delta
     return true
    if board.game.money+delta<0:return false
    board.game.money+=delta
    board.game.update_hud()
    return true
  ])
  content.supply_stock=board.guard_stock
  content.card_games=board.card_games
  if not disposable_shift:content.bind_book_inventory(board)
  content.setup(a.shift,board.guard_action,board.game.low_quality)
  if disposable_shift:content.back_button.text="К тестам"
  var room:Variant=board.game.separated
  if is_instance_valid(room) and room.has_method("consume_recent_guard_door") and room.consume_recent_guard_door():
   content.guard_door_opened()
  if not content.night.is_empty() and not content.night.finished:
   var warm:=GuardWarm.new()
   content.add_child(warm)
   warm.start(content)
  return
 frame("shift","Магазин «Щепка»" if a.id=="clerk" else C.title(a.id)+"  /  "+C.employer(a.id))
 button(568,12,172,"Заново · −$3",board.reset_task)
 if a.id=="loader":depot(a.shift)
 elif a.id=="clerk":shop(a.shift,message)
 else:
  if a.id in Yard.KEYS:Yard.draw(a.id,a.shift,self)
  elif a.id in Craft.KEYS:Craft.draw(a.id,a.shift,self)
  elif a.id in Services.JOB_IDS:Services.draw(a.id,a.shift,self)
  if a.id!="cleaner":ticker=word(24,465,912,64,a.shift.note,17,GOLD)

# Persistent board widgets: rebuilding every floor tile, goal stripe and
# button for each keyboard/touch move delayed ordinary Sokoban actions.
var depot_state:Dictionary={}
var depot_content:Control
var depot_bad:Dictionary={}
var depot_goals:Dictionary={}
var depot_boxes:Array[TextureRect]=[]
var depot_hero:TextureRect
var depot_counter:Label
var depot_note:Label
var depot_controls:Array[Button]=[]

func depot(s:Dictionary)->void:
 depot_state=s;depot_content=content
 depot_bad.clear();depot_goals.clear();depot_boxes.clear();depot_controls.clear()
 for y in 6:
  for x in 7:
   var p=Vector2i(x,y)
   var dx=68+x*70;var dy=87+y*71
   if p in s.walls:
    tile(dx,dy,69,69,"37514f")
    tile(dx,dy,69,5,"688077")
    tile(dx+5,dy+58,59,6,"263c40")
    continue
   art(dx,dy,69,69,"res://assets/floor_workshop.png")
   tile(dx+5,dy+5,59,59,"bc5946")
   depot_bad[p]=content.get_child(-1)
   if p in s.goals:
    tile(dx,dy,69,69,"dfab51")
    depot_goals[p]=content.get_child(-1)
    for j in 4:tile(dx+6+j*15,dy+3,7,63,"443524")
 for i in s.boxes.size():
  art(0,0,59,59,"res://assets/crate.png")
  depot_boxes.append(content.get_child(-1))
 art(0,0,65,66,"res://assets/family/sprites/%02d.png"%clampi(board.game.player_look_id,1,27))
 depot_hero=content.get_child(-1)
 var title="Рампа %d/%d  ·  %s"%[s.level+1,s.level_count,["","Старт","Опыт","Профи"][s.rank]] if s.level>=0 else "Прежняя смена"
 word(583,78,350,28,title,20,GOLD)
 depot_counter=word(583,108,350,26,"",17,JADE)
 word(583,137,350,24,best_score(s.level),16,MUTED)
 depot_note=word(583,164,350,68,"",16,MUTED)
 for i in 4:
  var offset=Vector2(Depot.DIRS[i])*70
  depot_controls.append(button(715+offset.x,308+offset.y,68,["←","↑","→","↓"][i],board.move_box.bind(i),true,63))
 depot_controls.append(button(609,456,287,"Отменить ход  /  Z",board.move_box.bind(4)))
 depot_refresh(s)

func depot_refresh(s:Dictionary)->void:
 if not is_instance_valid(depot_content) or depot_content!=content or not is_same(s,depot_state):
  shift();return
 for p in depot_bad:depot_bad[p].visible=p in s.bad_cells
 for p in depot_goals:depot_goals[p].color=Color("dfab51" if p not in s.boxes else "83ebb5")
 for i in s.boxes.size():
  var p:Vector2i=s.boxes[i]
  depot_boxes[i].position=Vector2(73+p.x*70,92+p.y*71)
 depot_hero.position=Vector2(70+s.hero.x*70,88+s.hero.y*71)
 depot_counter.text="Толчки  %d / %d     Ходы  %d / %d"%[s.pushes,s.par_pushes,s.steps,s.par_steps] if s.level>=0 else "Ходы: %d"%s.steps
 depot_note.text=s.note if s.note!="" else "Ящики на полосатые платформы. WASD / стрелки."
 depot_note.add_theme_color_override("font_color",GOLD if s.stuck else MUTED)
 for i in 4:depot_controls[i].disabled=s.stuck
 depot_controls[4].disabled=s.undo.is_empty()

func shop(s:Dictionary,message:String)->void:
 if s.phase=="failed":
  if is_instance_valid(scene):remove_child(scene);scene.queue_free();scene=null
  word(65,129,835,83,"Три клиента ушли. Выручка: $%d."%s.till,27,GOLD)
  word(65,224,824,94,s.reason+" Оплаты нет. Начни заново: поставку можно вызвать заранее, а покупателю объяснить задержку.",19,MUTED)
  button(65,356,300,"Вернуть смену",board.abandon)
  return
 if not is_instance_valid(scene):
  scene=Shop.new();scene.position=Vector2(20,83);add_child(scene)
  scene.setup(board.sell,board.game.low_quality)
 scene.update_shop(s,board.contract.variant)
 var j=s.active
 word(673,78,265,36,"Чеки %d/6  ·  ушли %d/3"%[s.served,s.lost.size()],17,GOLD)
 var hint=message
 var d=s.ledger
 word(390,12,168,50,"Бюджет $"+str(d.budget),16,JADE)
 if s.phase=="stock" and s.area=="dock":
  var sku=s.sku
  var o=M.shipment(d,sku)
  word(674,120,264,38,C.GOODS[sku]+"  ·  3 шт.",21,JADE)
  word(674,160,262,56,"Нужно: %d в очереди · %d до конца\nВ зале %d, на складе %d."%[M.demand(s,sku),M.demand_left(s,sku),s.stock[sku],s.reserve[sku]],16,MUTED)
  if o.is_empty():
   var regular=L.order_error(d,sku,false)
   var urgent=L.order_error(d,sku,true)
   button(670,226,267,"Заказ $%d  ·  3 хода"%L.COST[sku],board.sell.bind("order",sku),regular=="")
   button(670,283,267,"Экспресс $%d  ·  1 ход"%(L.COST[sku]+L.EXPRESS),board.sell.bind("express",sku),urgent=="")
   if regular!="":
    hint=regular
    var extra=M.recovery_item(s)
    if extra>=0:hint="Заказ блокирует резерв. В зале можно продать соседу: "+C.GOODS[extra]+"."
    elif not d.orders.is_empty():hint+=" Уже заказанный товар смотри на поддонах."
   elif urgent!="":hint="Только обычный заказ: останется $%d. Экспресс недоступен: нужен резерв."%(d.budget-L.COST[sku])
   else:hint="Выбери поддон. После заказа останется $%d, с экспрессом $%d."%[d.budget-L.COST[sku],d.budget-L.COST[sku]-L.EXPRESS]
  else:
   word(674,220,260,53,"Поставка №%d  ·  %s"%[o.id,"прибыла" if o.eta<=0 else "ещё %d х."%o.eta],17,JADE)
   if o.eta>0:button(670,283,267,"Ждать 1 ход",board.sell.bind("wait",0))
   else:word(674,277,262,69,"Забери товар, нажав на ящик у фургона.",17,GOLD)
  button(670,359,267,"Назад в зал",board.sell.bind("floor",0))
  if not o.is_empty() and o.eta==0:hint="Ящик №%d: коснись его у фургона. Потом перенеси товар на полку."%o.id
  elif hint=="":hint="Выбирай товар на поддоне. Во время доставки можно работать в зале."
 elif s.phase=="stock" and s.area=="equip":
  word(674,116,263,58,"Больше места на полке: 3 → 5 каждого товара.",16,MUTED)
  button(670,177,267,"Стеллаж установлен" if d.rack else "Стеллаж • $%d"%L.RACK_PRICE,board.sell.bind("upgrade",0),not d.rack)
  word(674,238,262,52,"Все товары на ленте за одно сканирование.",16,MUTED)
  button(670,293,267,"Сканер установлен" if d.scanner else "Сканер • $%d"%L.SCANNER_PRICE,board.sell.bind("upgrade",1),not d.scanner)
  button(670,360,267,"Назад в зал",board.sell.bind("floor",0))
  if hint=="":
   var spend=M.spending(d)
   hint="За всё время: оборудование $%d, товар $%d, срочность $%d. Выручка $%d."%[spend[0],spend[1],spend[2],d.turnover]
 elif s.phase=="stock":
  var chain=[]
  for i in 3:
   var count=s.orders[j].count(i)
   if count>0:chain.append(C.GOODS[i]+" ×"+str(count))
  word(672,116,270,57,M.who(s,j)+": "+", ".join(chain),16,PAPER)
  var need=M.needs(s,j)
  var missing="Есть всё" if need<0 else "Нет: "+C.GOODS[need]
  word(672,175,264,31,missing,17,JADE if need<0 else GOLD)
  button(670,212,267,"К кассе",board.sell.bind("checkout",0),need<0)
  button(670,269,267,"Купон −$1  •  +4 хода" if j not in s.held else "Уже договорились",board.sell.bind("hold",0),j not in s.held)
  var ready=d.orders.any(func(o):return o.eta==0)
  var dock="Принять" if ready else "В пути" if not d.orders.is_empty() else "Заказ"
  var urgent=button(670,328,119,dock,board.sell.bind("dock",0))
  if ready:urgent.add_theme_color_override("font_color",GOLD)
  button(798,328,139,"Оснащение",board.sell.bind("equip",0))
  var extra=M.recovery_item(s)
  if extra>=0:
   var at_shelf=s.stock[extra]>0
   button(670,382,267,("Сосед: %s  +$%d"%[C.GOODS[extra],C.PRICE[extra]]) if at_shelf else ("На полку: "+C.GOODS[extra]),board.sell.bind("walkin",extra),at_shelf,50)
   hint="Очередь ждёт дефицит. Продажа соседу даёт оборотные деньги, но не закрывает чек смены." if at_shelf else "Для разовой продажи сначала выложи «%s» на полку."%C.GOODS[extra]
  else:word(673,381,265,40,"Спрос смены: "+C.GOODS[s.promotion],16,JADE)
  if hint=="":
   if s.hand>=0:hint="В руках: "+C.GOODS[s.hand]+". Нажми на его полку."
   elif need<0:hint="К кассе или пополнить полки впрок? Выбирай, кого обслужить."
   elif s.reserve[need]>0:hint="Сначала нажми на ящик «%s» внизу, затем на полку со стрелкой."%C.GOODS[need]
   else:
    var pending=M.shipment(d,need)
    if pending.is_empty():hint="Нет запаса: нажми на пустой ящик «%s», затем закажи товар."%C.GOODS[need]
    elif pending.eta==0:hint="Поставка прибыла. Открой «Принять» и нажми на ящик у фургона."
    else:hint="До поставки %d х. Обслужи другого или выбери «В пути» → «Ждать 1 ход»."%pending.eta
 elif s.phase=="scan":
  word(674,117,251,75,"Коснись любого товара: сканер пробьёт всё." if d.scanner else "Пробей по очереди все товары на ленте.",18)
  for i in s.belt.size():
   var k=s.belt[i]
   word(674,209+36*i,252,32,("+ " if i in s.scanned else "   ")+C.GOODS[k]+"  $"+str(C.PRICE[k]),17,JADE if i in s.scanned else MUTED)
  word(674,335,250,57,"Чек: $%d"%s.total,24)
  hint="Касса • "+M.cashier_name(s)+". Покупатель платит "+("картой." if M.payment_card(s) else "наличными.")
 elif M.payment_card(s):
  word(674,153,264,74,"Оплата картой\n$%d"%s.total,21,JADE)
  button(670,271,264,"Принять карту",board.sell.bind("pay",0))
  hint="Терминал готов: проверь сумму и подтверди оплату."
 else:
  word(674,132,260,52,"Чек  $%d  /  дано  $%d"%[s.total,s.cash],18)
  word(674,189,260,48,"Сдача: $%d"%s.change,22,JADE)
  for i in 4:button(674+(i%2)*128,246+int(i/2)*58,121,"+$"+str(C.COINS[i]),board.sell.bind("coin",i))
  button(674,367,110,"Сброс",board.sell.bind("clear",0))
  button(793,367,132,"Отдать",board.sell.bind("pay",0))
  if hint=="":hint="Две ошибки в сдаче подряд — покупатель уйдёт без покупок."
 if s.notice!="" and s.area=="floor":hint=s.notice
 if s.reason!="":hint=s.reason+" Нажми «Купон», чтобы выиграть 4 хода."
 word(22,432,915,35,hint,16,GOLD)
 for k in s.queue.size():
  var who=s.queue[k]
  var x=22+306*k
  var ready=M.needs(s,who)<0
  var left=int(s.mood[who])
  var state="Не спешит" if M.paused(s) else "Уйдёт! %d х."%left if left<=2 else "Ждёт %d х."%left
  var tag=("› " if who==s.active else "")+M.who(s,who)+" · "+state
  if ready or (who==s.active and s.phase!="stock"):tag+=" ✓"
  var btn=button(x,473,295,tag,board.sell.bind("select",who),s.phase=="stock",54)
  if who==s.active:btn.add_theme_stylebox_override("normal",board.game.view.hud.chrome(Color("32574c"),GOLD,7))
  if left<=2:btn.add_theme_color_override("font_color",Color("ffb07a"))

func receipt(id:String,result:String,cash:int,n:int)->void:
 frame("receipt","Смена закрыта")
 word(62,115,824,50,C.employer(id)+" • "+C.title(id),24,GOLD)
 word(62,192,815,84,result,21)
 word(62,272,830,66,"+$%d   /   В кошельке $%d"%[cash,board.game.money],29,JADE)
 word(62,348,824,50,"Выполнено смен по профессии: %d"%n,18,MUTED)
 if board.guard_room=="":button(62,431,332,"К работе",list_jobs.bind({}))
 else:button(62,431,332,"Следующая смена",detail.bind("guard",board.resolve(board.guard_room)))


func confirm_deal(fresh:bool)->void:
 frame("guard_reset","Новая раздача?" if fresh else "Повторить раздачу?")
 var progress_copy:="Собранный пасьянс уже засчитан. Оплата за карты останется на 100%." if board.contract.shift.night.get("solved_deal",false) else "Карты и процент текущей раскладки сбросятся."
 word(34,150,850,102,progress_copy+" Часы, украденные мешки и время отдыха Жучки не сбросятся. Выплата только в 09:00.",23,MUTED)
 button(32,415,340,"Оставить карты",shift)
 button(550,415,370,"Раздать заново",board.guard_deal.bind(fresh))

func open_manual(id:String)->void:
 if is_instance_valid(manual) or not is_visible_in_tree():return
 manual=Manuals.volume(id,bookmarks.get(id,0),board.book_reading() if not disposable_shift else {})
 if manual==null:return
 manual.effects_muted=board.game.sound.muted
 if not disposable_shift:manual.progress_changed.connect(board.book_write_reading)
 manual.closed.connect(_unfold.bind(id))
 paused_players.clear()
 for audio in find_children("*","AudioStreamPlayer",true,false):
  if audio.playing and not audio.stream_paused:
   audio.stream_paused=true;paused_players.append(audio)
 hide()
 process_mode=Node.PROCESS_MODE_DISABLED
 get_parent().add_child(manual)

func close_manual()->void:
 if is_instance_valid(manual):manual.close_reader()

func _unfold(page_index:int,id:String)->void:
 bookmarks[id]=page_index
 manual.queue_free();manual=null
 process_mode=Node.PROCESS_MODE_INHERIT
 show()
 for audio in paused_players:
  if is_instance_valid(audio):audio.stream_paused=false
 paused_players.clear()
