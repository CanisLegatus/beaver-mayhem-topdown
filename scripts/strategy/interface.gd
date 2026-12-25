extends RefCounted
const Symbols=preload("res://scripts/strategy/atlas_symbols.gd")
const Signals=preload("res://scripts/strategy/map_signals.gd")
const Civilians=preload("res://scripts/strategy/civilian_life.gd")
var view
var game
var selected=""
var faction="beaver"
var current_tab="overview"
var live_label
var feed_label
var timer=0.0
var guard_message=""
var details_scroll:ScrollContainer
var legend_scroll:ScrollContainer
var map_heading:Label
var map_commands:Button
func setup(v):view=v;game=v.game
func row(container,text,action=null):
 if action==null:
  var l=Label.new();l.text=text;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.add_theme_font_size_override("font_size",17);container.add_child(l);return l
 var b=Button.new();b.text=text;b.custom_minimum_size.y=48;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_size_override("font_size",16);b.pressed.connect(action);container.add_child(b);return b
func live_text()->String:
 var s=game.strategy.state
 if current_tab=="guard" and s.territories.has(selected):
  var f=s.territories[selected].owner;var r=s.security.memory(f)
  return "Stop! "+f.to_upper()+" territory. You need permission to enter. Leave restricted faction territory or negotiate local passage.\n\nWarning expires in %d seconds. Strategic time continues.\nState: %s · suspicion %d\n%s"%[maxi(0,ceili(r.deadline-s.time)),r.state,int(r.suspicion),guard_message]
 if current_tab in ["territory","computer"] and s.territories.has(selected):
  var t=s.territories[selected];var b=s.factions.get(t.owner,{})
  if t.id=="frontier":
   var services=0
   for post in game.level.model.civilians.service_posts.values():
    if s.key(Vector2i(post.rect.position/800))=="frontier":services+=1
   return "Владелец · нет
Гарнизон · нет
Штаб · нет

На нейтральном кольце %d заведений. При увеличении карты видны торговые точки и продавцы. На дорогах иногда встречаются банды."%services
  var detail=Signals.capture_details(game.strategy,t,true)
  var services=""
  var civilians=game.level.model.civilians
  for id in civilians.service_posts:
   var bld=civilians.service_posts[id]
   if s.key(Vector2i(bld.rect.position/800))!=t.id:continue
   var seller=civilians.staff_at(id)
   services+="%s · %s · %s\n"%[bld.type.capitalize(),seller.get("name",""),civilians.post_status(id,s)]
  var public_sites=game.level.model.get("civic_sites")
  if public_sites is Dictionary and public_sites.has(t.id):
   var site_titles:=[]
   for role in ["police","hospital","civil_admin"]:
    if public_sites[t.id].has(role):site_titles.append({"police":"Полиция","hospital":"Больница","civil_admin":"Администрация"}[role])
   if not site_titles.is_empty():services+=" · ".join(site_titles)+"\n"
  var structures=[]
  for kind in t.buildings:structures.append("%s %d"%[kind.capitalize(),t.buildings[kind].level])
  var text="Владелец · %s    Состояние · %s\nМестный гарнизон · %d бойцов\nШтаб · %d / 400 HP\nМестные ресурсы · %d    Запасы · %d%%\nСнабжение · %s\n\nРЕСУРСЫ ВЛАДЕЛЬЦА\nКазна $%d · дерево %d · промышленность %d\nТехнологии · %d    Исследования · %.1f\nДоход %.1f · содержание %.1f\n\nПОСТРОЙКИ\n%s"%[faction_name(t.owner),{"Secure":"спокойно","Contested":"бой","Occupied":"оккупирована"}.get(t.status,t.status),t.garrison,t.base_hp,t.resources,t.stock,"есть маршрут" if t.supplied else "прервано",b.get("cash",0),b.get("wood",0),b.get("industry",0),b.get("tech",0),b.get("research",0),b.get("income",0),b.get("expenses",0),", ".join(structures) if not structures.is_empty() else "Пока нет"]
  var engaged:int=s.troop_count(t.id)-int(t.garrison)
  if engaged>0:text+="\nНа обороне отдельно от гарнизона · %d"%engaged
  var outbound:int=0
  for order in s.operations.values():
   if order.get("purpose","")=="reinforce" and order.source==t.id and order.status in ["Traveling","Stranded","Unloading"]:
    outbound+=order.soldiers.size()
  if outbound>0:text+="\nПодкрепление из сектора в пути · %d"%outbound
  text+="\nГарнизон нанимает новых бойцов за счёт казны, если сектор спокоен и снабжается."
  if not t.queue.is_empty():text+="\nВ строительстве · "+t.queue[0].kind.capitalize()
  var battles=s.battles.summary(t.id)
  text+="\n\nБОИ И ПОДКРЕПЛЕНИЯ\n"+(battles if not battles.is_empty() else "Нет активных боёв и подкреплений.")
  if detail!="":text+="\n"+detail
  if services!="":text+="\n\nУСЛУГИ\n"+services.strip_edges()
  return text+"\n\n"+fleet_text(t.id)
 var text="LIVE WORLD  %s · player $%d\n"%[Civilians.clock_text(s.time),game.money]
 for f in s.FACTIONS:
  var b=s.factions[f];var count=0
  for t in s.territories.values():
   if t.owner==f:count+=1
  text+="\n%s · %d provinces · tech %d\n$%d · income %.1f / upkeep %.1f\nReputation %d · trust %d · fear %d\n%s\n"%[faction_name(f).to_upper(),count,b.tech,b.cash,b.income,b.expenses,s.reputation[f],s.trust[f],s.fear[f],b.intent]
 return text
func refresh(dt):
 if game.mode not in ["map","strategy"]:return
 timer-=dt
 if timer>0:return
 timer=.25
 if is_instance_valid(live_label):live_label.text=live_text()
 if is_instance_valid(feed_label):
  var news=game.strategy.state.news;var text=""
  for i in range(news.size()-1,maxi(-1,news.size()-15),-1):text+="[%02d:%02d] %s\n\n"%[int(news[i].time)/60,int(news[i].time)%60,news[i].text]
  feed_label.text=text
func open(tab="overview",message=""):
 current_tab=tab;game.controls.reset();game.mode="strategy";view.map_open=false;view.clear_panel();live_label=null;feed_label=null
 var s=game.strategy.state
 var commands_available:bool=game.can_issue_civic_orders()
 var map_tab=tab=="territory"
 if not map_tab:view.label(view.panel,"FACTION COMMAND",Vector2(28,20),30,Color("efca88"))
 for i in range(4):
  var target=["overview","territory","diplomacy","news"][i]
  var nav_x=500+i*110 if map_tab else 476+i*115
  var nav_y=70 if map_tab else 20
  var nav=view.button(view.panel,["FACTIONS","LIVE MAP","TREATIES","NEWS"][i],Vector2(nav_x,nav_y),Vector2(104,46),func():open(target))
  nav.add_theme_font_size_override("font_size",15)
  nav.disabled=target==tab
  if map_tab:nav.text=["ФРАКЦИИ","КАРТА","ДОГОВОРЫ","НОВОСТИ"][i]
 if map_tab:
  game.mode="map";view.begin_live_atlas()
  if not s.territories.has(selected):selected=s.key(Vector2i(game.player.position/800))
  var canvas=preload("res://scripts/strategy/live_map.gd").new()
  canvas.setup(game,select_map_province)
  canvas.position=Vector2(24,68);canvas.size=canvas.custom_minimum_size
  canvas.selected=selected;view.panel.add_child(canvas)
  canvas.controls(view)
  var sidebar=Rect2(503,280,427,178)
  map_heading=view.label(view.panel,"",Vector2(503,17),23,Color("efca88"))
  var details=view.scroll_column(sidebar,8)
  details_scroll=details.get_parent()
  live_label=row(details,"")
  var legend=view.scroll_column(sidebar,8)
  legend_scroll=legend.get_parent();legend_scroll.hide()
  build_legend(legend,s.COLORS)
  view.button(view.panel,"ЛЕГЕНДА",Vector2(503,470),Vector2(130,50),show_legend)
  view.button(view.panel,"К ИГРОКУ",Vector2(30,12),Vector2(150,48),canvas.recenter)
  view.button(view.panel,"ВЕСЬ МИР",Vector2(190,12),Vector2(150,48),func():canvas.zoom_at(Vector2.ONE*225,1.0/canvas.zoom))
  if not canvas.job_pin().is_empty():view.button(view.panel,"К РАБОТЕ",Vector2(350,12),Vector2(124,48),canvas.recenter_job)
  map_commands=view.button(view.panel,"КОМАНДЫ",Vector2(646,470),Vector2(130,50),func():open("computer"))
  view.button(view.panel,"В ЗДАНИЕ" if game.administration_open else "В ИГРУ",Vector2(789,470),Vector2(141,50),game.resume)
  canvas.bind_controls(view.panel)
  select_map_province(selected)
  return
 var summary=view.scroll_column(Rect2(28,84,422,366))
 var list=view.scroll_column(Rect2(476,84,456,366))
 if message!="":row(list,message)
 if not commands_available and tab in ["computer","diplomacy","overview"]:
  live_label=row(summary,live_text())
  row(list,"Только просмотр")
  row(list,"Захваты, снабжение, договоры и задания сначала оформляются в администрации населённого сектора.")
 elif tab=="computer":
  if not s.territories.has(selected):selected=s.key(Vector2i(game.player.position/800))
  live_label=row(summary,live_text())
  if selected!="frontier":
   var t=s.territories[selected]
   for f in s.FACTIONS:row(list,"Represent "+f+ (" ✓" if faction==f else ""),func():faction=f;open("computer"))
   row(list,"Захватить провинцию" if game.strategy.admin_capture_site(selected) else "Attack headquarters / take province (%d chunks)"%t.cells.size(),func():
    if game.strategy.begin_capture(selected,faction):
     game.resume()
     if game.strategy.admin_capture_site(selected) and is_instance_valid(game.separated):
      game.separated.show_note("Захват начат. Выйдите и удерживайте площадку перед входом.")
    else:open("computer",game.strategy.capture_refusal(selected,faction)))
   if not game.administration_open:
    row(list,"Sabotage power: work at HQ for 15 sec",func():
     if not game.strategy.begin_sabotage(selected):open("computer","Reach the enemy HQ computer first."))
   for amount in [3,6,10]:
    row(list,"Commission %d soldiers / $%d"%[amount,amount*20],func():
     if game.money<amount*20 or s.reputation[faction]<15:open("computer","Need carried funds and friendly command access.");return
     var operation=s.order(faction,selected,amount,true)
     if operation=="":open("computer",s.fleet.last_error if s.fleet.last_error!="" else "Need road-connected supplied reserves, faction materials and a free operation slot.");return
     game.money-=amount*20;open("computer","Army commissioned: "+operation))
   if not s.hostile("player",t.owner):
    for role in ["supply","infantry"]:
     var models=preload("res://scripts/strategy/war_balance.gd").MODELS
     if not models.has(t.owner+"_"+role):continue
     var spec=models[t.owner+"_"+role]
     row(list,"Buy "+spec.name+" / $%d · %d wood · %d industry"%[spec.cash,spec.wood,spec.industry],func():
      var id=s.fleet.buy(selected,role);open("computer","Purchased "+id if id!="" else s.fleet.last_error))
    for kind in s.BUILDINGS:
     row(list,"Build / upgrade "+kind+" ($50 contribution)",func():
      if game.money>=50 and s.build(selected,kind,t.owner):game.money-=50;s.reward(t.owner,"build-"+selected+kind+str(s.level(t,kind)),5);open("computer","Construction started.")
      else:open("computer","Need materials, a free building pad and an empty construction queue."))
    row(list,"Repair fort / HQ ($40 / $60 faction funds)",func():
     if s.repair(selected,t.owner):
      for id in s.contracts.accepted:
       if s.contracts.accepted[id].territory==selected:s.contracts.contribute(id)
     if t.base_hp<400 and s.factions[t.owner].cash>=60:s.factions[t.owner].cash-=60;t.base_hp=400
     open("computer"))
    row(list,"Send supplies here ($35 faction funds)",func():
     var delivery=""
     for source in s.territories.values():
      if source.owner==t.owner and source.id!=t.id:
       delivery=s.dispatch_supply(source.id,t.id,t.owner)
       if delivery!="":break
     open("computer","Convoy dispatched: "+delivery if delivery!="" else (s.fleet.last_error if s.fleet.last_error!="" else "No friendly route / supplies available.")))
    row(list,"Escort nearby Trump to this HQ",func():
     if game.strategy.escort(selected):game.resume()
     else:open("computer","Stand near Trump. Defeat hostile guards or negotiate access first."))
 elif tab=="diplomacy":
  live_label=row(summary,live_text())
  for f in s.FACTIONS:
   row(list,f.to_upper()+" agreements: "+str(s.treaties.get(s.pair("player",f),{})))
   for kind in s.AGREEMENT_MIN:
    row(list,"Negotiate "+kind+" / "+f,func():
     var q=s.propose(f,kind);open("diplomacy","Terms: $%d, expires in 5 min. %s"%[q.fee,"Ready to sign." if q.available else "Improve reputation/trust or demonstrate deterrence."]))
   if s.negotiations.has(f):
    var q=s.negotiations[f]
    row(list,"Accept "+q.kind+" / $%d"%q.fee,func():
     var cost=s.negotiations.get(f,{}).get("fee",0)
     if game.money>=cost and s.accept_terms(f):game.money-=cost;open("diplomacy","Agreement signed.")
     else:open("diplomacy","Terms unavailable, expired, or insufficient cash."))
 elif tab=="news":
  live_label=row(summary,live_text())
  feed_label=row(list,"")
 else:
  live_label=row(summary,live_text())
  for f in s.FACTIONS:
   row(list,"Invest $40 in "+f,func():
    if game.money<40:open("overview","Need $40.");return
    game.money-=40;s.factions[f].cash+=40;s.reward(f,"donation-"+f+str(int(s.time/300)),8);open("overview","Investment recorded."))
  row(list,"ДОСТУПНЫЕ ЗАДАНИЯ")
  var offers:Array=s.contracts.offers(s)
  if offers.is_empty():row(list,"Новых заданий пока нет.")
  for offer in offers:row(list,"Accept "+offer.kind+" · "+s.place(offer.territory)+" / $%d"%offer.reward,func():s.contracts.accept(offer);open())
  for id in s.contracts.accepted:
   row(list,"Claim "+id,func():
    var reward=s.contracts.claim(s,id);game.money+=reward;open("overview","Paid $%d. Live world outcome and your contribution are required."%reward))
  row(list,"Achievements: "+str(s.achievements.keys()))
  row(list,"Great Beaver Dam / $500 + 500 wood",func():
   var forts=0
   for t in s.territories.values():
    if t.owner=="beaver" and s.level(t,"fort")>0:forts+=1
   if not s.achievements.has("great-dam") and forts>=3 and game.money>=500 and s.factions.beaver.wood>=500:game.money-=500;s.factions.beaver.wood-=500;s.achievements["great-dam"]=true;s.event("Great Beaver Dam completed.")
   open())
 view.return_button("В АДМИНИСТРАЦИЮ" if game.administration_open else "BACK TO WORLD")
 refresh(1)
func faction_name(id:String)->String:
 return {"redneck":"Лесорубы","beaver":"Бобры","spacex":"SpaceX","outcast":"Изгои","neutral":"Нейтральная территория"}.get(id,id)

func select_map_province(id:String):
 selected=id
 details_scroll.show();legend_scroll.hide()
 details_scroll.scroll_vertical=0
 map_heading.clip_text=true;map_heading.size=Vector2(427,35)
 map_heading.text="Нейтральное кольцо" if id=="frontier" else game.strategy.state.place(id).replace("province","район")
 map_heading.modulate=Color.WHITE if id=="frontier" else Color(game.strategy.state.COLORS[game.strategy.state.territories[id].owner]).lightened(.46)
 map_commands.disabled=id=="frontier" or not game.can_issue_civic_orders()
 refresh(1)

func show_legend():
 if legend_scroll.visible:select_map_province(selected);return
 details_scroll.hide();legend_scroll.show()
 map_heading.text="Легенда карты";map_heading.modulate=Color.WHITE

func build_legend(container,colors):
 row(container,"СЛОИ И МАРШРУТ")
 row(container,"«Транспорт», «Здания» и «Фронт» — готовые наборы. Переключатели под ними работают отдельно. Нажмите «Всё» для сброса.")
 row(container,"Двойное касание или щипок — масштаб. На ПК — колесо и перетаскивание.")
 row(container,"В режиме района коснитесь места. Золотая линия — дороги, пунктир — подходы. Проверьте доступ к району и обходы у входа.")
 var express:bool=game.transit_network.lines.any(func(line):return line.get("service_class","")=="express")
 legend_entry(container,"metro","Метро · пунктиром экспресс" if express else "Метро · двойной контур — пересадка",Color.TRANSPARENT)
 legend_entry(container,"bus","Автобус · остановки при увеличении",Color.TRANSPARENT)
 legend_entry(container,"shop","Магазин · разведанный квартал",Color.TRANSPARENT)
 row(container,"ВЛАДЕНИЯ")
 for faction_id in ["beaver","redneck","spacex","neutral","outcast"]:
  legend_entry(container,"",faction_name(faction_id),colors[faction_id])
 row(container,"ОБЪЕКТЫ И ПЕРЕМЕЩЕНИЯ")
 for entry in [["player","Игрок"],["target","Цель расследования"],["hq","Штаб провинции"],["police","Полицейское управление"],["hospital","Больница"],["civil_admin","Администрация"],["home","Мой дом"],["battle","Активный бой · таймер рядом"],["attacker","Атакующая сторона"],["defender","Обороняющаяся сторона"],["reserve","Маршрут подкрепления"],["supply","Конвой снабжения"],["service","Заведение"],["open","Продавец работает"],["closed","Продавец недоступен"],["resident","Житель"]]:
  legend_entry(container,entry[0],entry[1],Color.TRANSPARENT)

func legend_entry(container,kind:String,title:String,swatch:Color):
 var line=HBoxContainer.new();line.custom_minimum_size.y=23;container.add_child(line)
 var mark=Control.new();mark.custom_minimum_size=Vector2(32,23);line.add_child(mark)
 mark.draw.connect(func():
  if kind=="":mark.draw_rect(Rect2(5,6,14,11),swatch)
  elif kind in ["metro","bus","shop","police","hospital","civil_admin","home"]:preload("res://scripts/strategy/atlas_layers.gd").glyph(mark,kind,Vector2(13,11),Color("73dbc6") if kind=="metro" else Color("a2c9ff"))
  else:Symbols.draw_mark(mark,kind,Vector2(13,11)))
 var caption=row(line,title)
 caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func computer(id):selected=id;open("computer")

func fleet_text(zone)->String:
 var s=game.strategy.state;var text="FLEET
"
 for v in s.fleet.vehicles.values():
  if v.home!=zone:continue
  text+="%s · %s · HP %d · %d passengers
"%[s.fleet.model(v).name,v.status,v.hp,v.passengers.size()]
 return text+"
"
func guard_dialogue(zone,message=""):
 game.controls.reset();game.mode="strategy";view.map_open=false;view.clear_panel();current_tab="guard";selected=zone;guard_message=message;live_label=null;feed_label=null
 var s=game.strategy.state
 view.title("TERRITORY GUARD")
 live_label=row(view.scroll_column(Rect2(28,88,424,390)),live_text())
 view.button(view.panel,"Comply / leave territory",Vector2(484,88),Vector2(448,56),game.resume)
 view.button(view.panel,"Negotiate passage",Vector2(484,158),Vector2(448,56),func():
  if s.security.negotiate(zone):game.resume()
  else:guard_dialogue(zone,"No free passage. Paid transit remains available unless you attacked."))
 view.button(view.panel,"Pay $35 / 5 minute local permit",Vector2(484,228),Vector2(448,56),func():
  if s.security.pay(zone,game.money):game.money-=35;game.resume()
  else:guard_dialogue(zone,"Insufficient money or an active attack record."))
 view.button(view.panel,"Ignore warning / return to world",Vector2(484,298),Vector2(448,56),game.resume)
