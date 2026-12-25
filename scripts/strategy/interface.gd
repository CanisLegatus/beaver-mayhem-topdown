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
var map_details_button:Button
var map_expanded:=false
var admin_section:="military"
const BUILD_NAMES={"fort":"Укрепление","barracks":"Казармы","workshop":"Мастерская","resource":"Добыча","technology":"Лаборатория"}
const CONTRACT_NAMES={"defend":"Защитить район","recover":"Вернуть район","repair":"Восстановить укрепление","build":"Помочь строительству","sabotage":"Подорвать инфраструктуру","supply":"Сопроводить снабжение","witness":"Найти свидетеля"}
const VEHICLE_NAMES={"Logging supply truck":"Лесовоз снабжения","Lumberjack troop truck":"Транспорт лесорубов","Timber supply truck":"Грузовик снабжения","Beaver log armored carrier":"Броневик бобров"}
const STATE_NAMES={"Secure":"Спокойно","Contested":"Бой","Occupied":"Оккупирован","Recovering":"Восстанавливается","Traveling":"В пути","Parked":"На стоянке","Unloading":"Высадка","Stranded":"Задержан","Completed":"Завершён","Failed":"Не выполнен","Preparing":"Подготовка","Patrol":"Патруль","Hostile":"Враждебность","Suspicious":"Подозрение","Warning":"Предупреждение"}
const FONT=preload("res://assets/ui/front_menu/menu-text.ttf")
const BOLD=preload("res://assets/ui/front_menu/menu-bold.ttf")
const CREAM=Color("efe5ce")
const MUTED=Color("aebbb7")
const GOLD=Color("e8bc78")
const TEAL=Color("78c5b0")
const INK=Color("162023")
func words(value:String)->String:
 var out=value.replace("province","район").replace("Border wilderness","Нейтральное кольцо")
 for f in ["beaver","redneck","spacex","outcast"]:out=out.replace(f+" ·",faction_name(f)+" ·")
 return out
func state_name(value:String)->String:return STATE_NAMES.get(value,value)
func section(container,title:String):
 var l=row(container,title);l.add_theme_font_override("font",BOLD);l.add_theme_color_override("font_color",GOLD);l.add_theme_font_size_override("font_size",18);return l
func muted(container,text:String):
 var l=row(container,text);l.add_theme_color_override("font_color",MUTED);l.add_theme_font_size_override("font_size",16);return l
func action(container,text:String,callback:Callable,reason:=""):
 var b=row(container,text,callback)
 if reason!="":b.disabled=true;muted(container,reason)
 return b
func set_section(id:String):
 admin_section=id;open("computer")

func setup(v):view=v;game=v.game
func row(container,text,action=null):
 if action==null:
  var l=Label.new();l.text=text;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.add_theme_font_size_override("font_size",17);l.add_theme_font_override("font",FONT);l.add_theme_color_override("font_color",CREAM);container.add_child(l);return l
 var b=Button.new();b.text=text;b.custom_minimum_size.y=48;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_size_override("font_size",16);b.add_theme_font_override("font",BOLD);b.add_theme_color_override("font_color",CREAM);b.pressed.connect(action)
 for state in ["normal","hover","pressed","disabled","focus"]:
  var style=StyleBoxFlat.new();style.bg_color={"normal":Color("263431"),"hover":Color("334640"),"pressed":Color("405046"),"disabled":Color("20292a"),"focus":Color.TRANSPARENT}[state];style.border_color=GOLD if state=="focus" else Color("42514c");style.set_border_width_all(1);style.set_corner_radius_all(3);style.content_margin_left=10;style.content_margin_right=10;b.add_theme_stylebox_override(state,style)
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT;container.add_child(b);return b
func live_text()->String:
 var s=game.strategy.state
 if current_tab=="guard" and s.territories.has(selected):
  var f=s.territories[selected].owner;var r=s.security.memory(f)
  return "Вы на территории: "+faction_name(f)+". Нужен пропуск. Покиньте район или договоритесь о проходе.\n\nДо окончания предупреждения: %d с. Время продолжает идти.\nСостояние: %s · подозрение %d\n%s"%[maxi(0,ceili(r.deadline-s.time)),state_name(r.state),int(r.suspicion),guard_message]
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
  var inbound:=0;var outbound:=0
  for order in s.operations.values():
   if order.get("purpose","")!="reinforce" or order.status not in ["Traveling","Stranded","Unloading"]:continue
   if order.target==t.id:inbound+=order.soldiers.size()
   if order.source==t.id:outbound+=order.soldiers.size()
  var short_text:="%s · %s\nГарнизон: %d  ·  Снабжение: %s\nПодкрепления: к району %d / из района %d"%[faction_name(t.owner),state_name(t.status),t.garrison,"есть маршрут" if t.supplied else "прервано",inbound,outbound]
  var detail=Signals.capture_details(game.strategy,t,true)
  if current_tab=="territory" and not map_expanded:return short_text+("\n"+detail if detail!="" else "")

  var services=""
  var civilians=game.level.model.civilians
  for id in civilians.service_posts:
   var bld=civilians.service_posts[id]
   if s.key(Vector2i(bld.rect.position/800))!=t.id:continue
   var seller=civilians.staff_at(id)
   services+="%s · %s · %s\n"%[{"shop":"Магазин","tavern":"Таверна","weapon":"Оружейная","workshop":"Мастерская","clinic":"Больница"}.get(bld.type,bld.type),seller.get("name",""),state_name(civilians.post_status(id,s))]
  var public_sites=game.level.model.get("civic_sites")
  if public_sites is Dictionary and public_sites.has(t.id):
   var site_titles:=[]
   for role in ["police","hospital","civil_admin"]:
    if public_sites[t.id].has(role):site_titles.append({"police":"Полиция","hospital":"Больница","civil_admin":"Администрация"}[role])
   if not site_titles.is_empty():services+=" · ".join(site_titles)+"\n"
  var structures=[]
  for kind in t.buildings:structures.append("%s %d"%[BUILD_NAMES.get(kind,kind),t.buildings[kind].level])
  var text="Владелец · %s    Состояние · %s\nМестный гарнизон · %d бойцов\nШтаб · %d / 400\nМестные ресурсы · %d    Запасы · %d%%\nСнабжение · %s\n\nРЕСУРСЫ ВЛАДЕЛЬЦА\nКазна $%d · дерево %d · промышленность %d\nТехнологии · %d    Исследования · %.1f\nДоход %.1f · содержание %.1f\n\nПОСТРОЙКИ\n%s"%[faction_name(t.owner),state_name(t.status),t.garrison,t.base_hp,t.resources,t.stock,"есть маршрут" if t.supplied else "прервано",b.get("cash",0),b.get("wood",0),b.get("industry",0),b.get("tech",0),b.get("research",0),b.get("income",0),b.get("expenses",0),", ".join(structures) if not structures.is_empty() else "Пока нет"]
  var engaged:int=s.troop_count(t.id)-int(t.garrison)
  if engaged>0:text+="\nНа обороне отдельно от гарнизона · %d"%engaged
  text+="\nПодкрепления: к району %d / из района %d"%[inbound,outbound]
  text+="\nГарнизон нанимает новых бойцов за счёт казны, если сектор спокоен и снабжается."
  if not t.queue.is_empty():text+="\nВ строительстве · "+BUILD_NAMES.get(t.queue[0].kind,t.queue[0].kind)
  var battles=words(s.battles.summary(t.id))
  text+="\n\nБОИ И ПОДКРЕПЛЕНИЯ\n"+(battles if not battles.is_empty() else "Нет активных боёв и подкреплений.")
  if detail!="":text+="\n"+detail
  if services!="":text+="\n\nУСЛУГИ\n"+services.strip_edges()
  return text+"\n\n"+fleet_text(t.id)
 var text="МИР  %s · Ваши средства $%d\n"%[Civilians.clock_text(s.time),game.money]
 for f in s.FACTIONS:
  var b=s.factions[f];var count=0
  for t in s.territories.values():
   if t.owner==f:count+=1
  text+="\n%s · %d районов · технологии %d\n$%d · доход %.1f / расходы %.1f\nРепутация %d · доверие %d · страх %d\n"%[faction_name(f).to_upper(),count,b.tech,b.cash,b.income,b.expenses,s.reputation[f],s.trust[f],s.fear[f]]
 return text
const NewsLocale=preload("res://scripts/strategy/news_locale.gd")
func news_text(value:String)->String:return NewsLocale.translate(value)

func refresh(dt):
 if game.mode not in ["map","strategy"]:return
 timer-=dt
 if timer>0:return
 timer=.25
 if is_instance_valid(live_label):live_label.text=live_text()
 if is_instance_valid(feed_label):
  var news=game.strategy.state.news;var text=""
  for i in range(news.size()-1,maxi(-1,news.size()-15),-1):text+="[%02d:%02d] %s\n\n"%[int(news[i].time)/60,int(news[i].time)%60,news_text(str(news[i].text))]
  feed_label.text=text
func open(tab="overview",message=""):
 if tab in ["overview","diplomacy"]:
  current_tab=tab
  view.open_dossier("factions");return
 current_tab=tab;game.controls.reset();game.mode="strategy";view.map_open=false;view.clear_panel();live_label=null;feed_label=null
 var s=game.strategy.state
 var commands_available:bool=game.can_issue_civic_orders()
 var map_tab=tab=="territory"
 if not map_tab:view.label(view.panel,{"computer":"Администрация","orders":"Поручения и вклады","news":"Сводка событий"}.get(tab,"Районы"),Vector2(28,20),30,Color("efca88"))
 for i in range(4):
  var target=["overview","territory","orders","news"][i]
  var nav_x=500+i*110 if map_tab else 476+i*115
  var nav_y=70 if map_tab else 20
  var nav=view.button(view.panel,["Фракции","Карта","Поручения","Сводка"][i],Vector2(nav_x,nav_y),Vector2(104,46),func():open(target))
  nav.add_theme_font_size_override("font_size",15)
  nav.disabled=target==tab
  if map_tab:nav.text=["Фракции","Карта","Поручения","Сводка"][i]
 if map_tab:
  game.mode="map";view.begin_live_atlas()
  if not s.territories.has(selected):selected=s.key(Vector2i(game.player.position/800))
  var canvas=preload("res://scripts/strategy/live_map.gd").new()
  canvas.setup(game,select_map_province)
  canvas.position=Vector2(24,68);canvas.size=canvas.custom_minimum_size
  canvas.selected=selected;view.panel.add_child(canvas)
  canvas.controls(view)
  map_expanded=false
  map_details_button=view.button(view.panel,"Подробности района",Vector2(503,274),Vector2(427,44),toggle_map_details)
  map_details_button.name="ProvinceDetails"
  var sidebar=Rect2(503,322,427,136)
  map_heading=view.label(view.panel,"",Vector2(503,17),23,Color("efca88"))
  var details=view.scroll_column(sidebar,8)
  details_scroll=details.get_parent()
  live_label=row(details,"")
  var legend=view.scroll_column(sidebar,8)
  legend_scroll=legend.get_parent();legend_scroll.hide()
  build_legend(legend,s.COLORS)
  view.button(view.panel,"ЛЕГЕНДА",Vector2(503,470),Vector2(130,50),show_legend)
  var to_player:Button=view.button(view.panel,"К ИГРОКУ",Vector2(30,12),Vector2(102,48),canvas.recenter)
  var to_world:Button=view.button(view.panel,"ВЕСЬ МИР",Vector2(138,12),Vector2(105,48),func():canvas.zoom_at(Vector2.ONE*225,1.0/canvas.zoom))
  to_player.add_theme_font_size_override("font_size",15);to_world.add_theme_font_size_override("font_size",15)
  if not canvas.job_pin().is_empty():
   var to_job:Button=view.button(view.panel,"К РАБОТЕ",Vector2(249,12),Vector2(102,48),canvas.recenter_job)
   to_job.add_theme_font_size_override("font_size",15)
  map_commands=view.button(view.panel,"КОМАНДЫ",Vector2(646,470),Vector2(130,50),func():open("computer"))
  view.button(view.panel,"В ЗДАНИЕ" if game.administration_open else "В ИГРУ",Vector2(789,470),Vector2(141,50),game.resume)
  canvas.bind_controls(view.panel)
  select_map_province(selected)
  return
 var body_top:=84.
 if tab=="computer" and commands_available:
  for i in 3:
   var key:String=["military","supply","build"][i]
   var b:Button=view.button(view.panel,["Захват и оборона","Снабжение","Строительство"][i],Vector2(28+i*303,78),Vector2(293,46),set_section.bind(key))
   b.disabled=admin_section==key;b.name="Admin_"+key
  body_top=132.
 var summary=view.scroll_column(Rect2(28,body_top,422,450-body_top))
 var list=view.scroll_column(Rect2(476,body_top,456,450-body_top))
 if message!="":
  var status_label=row(list,message);status_label.add_theme_color_override("font_color",TEAL)
 if not commands_available and tab in ["computer","orders"]:
  live_label=row(summary,live_text())
  row(list,"Только просмотр")
  row(list,"Захваты, снабжение, договоры и задания сначала оформляются в администрации населённого сектора.")
 elif tab=="computer":
  if not s.territories.has(selected):selected=s.key(Vector2i(game.player.position/800))
  live_label=row(summary,live_text())
  if selected!="frontier":
   var t=s.territories[selected]
   section(list,words(s.place(selected)))
   muted(list,"Ваши средства: $%d   ·   Фракционная казна: $%d"%[game.money,int(s.factions.get(t.owner,{}).get("cash",0))])
   if admin_section=="military":
    var selector:=OptionButton.new();selector.custom_minimum_size.y=48;selector.add_theme_font_size_override("font_size",17)
    for f in s.FACTIONS:selector.add_item(faction_name(f))
    selector.select(maxi(0,s.FACTIONS.find(faction)));selector.item_selected.connect(func(i):faction=s.FACTIONS[i];open("computer"))
    muted(list,"От имени фракции:");list.add_child(selector)
    action(list,"Захватить район" if game.strategy.admin_capture_site(selected) else "Захватить штаб района",func():
     if game.strategy.begin_capture(selected,faction):
      game.resume()
      if game.strategy.admin_capture_site(selected) and is_instance_valid(game.separated):game.separated.show_note("Захват начат. Выйдите и удерживайте площадку перед входом.")
     else:open("computer",game.strategy.capture_refusal(selected,faction)),game.strategy.capture_refusal(selected,faction))
    if not game.administration_open:
     row(list,"Диверсия у штаба · 15 секунд",func():
      if not game.strategy.begin_sabotage(selected):open("computer","Подойдите к компьютеру вражеского штаба."))
    section(list,"Вызов бойцов")
    muted(list,"Нужна репутация не ниже 15 у выбранной фракции, действующий маршрут и резервы.")
    for amount in [3,6,10]:
     var budget:Dictionary=s.factions[faction]
     var reason:="Не хватает денег" if game.money<amount*20 else "Репутация ниже 15" if s.reputation[faction]<15 else "Недостаточно ресурсов фракции" if budget.cash<amount*14 or budget.wood<amount*3 else "Нет соседнего резерва для атаки" if not s.can_attack(faction,selected) else ""
     action(list,"%d бойцов · $%d из кошелька\nКазна $%d · дерево %d"%[amount,amount*20,amount*14,amount*3],func():
      if game.money<amount*20 or s.reputation[faction]<15:open("computer","Недостаточно денег или репутации.");return
      var operation=s.order(faction,selected,amount,true)
      if operation=="":open("computer",fleet_error(s.fleet.last_error,"Нет доступных резервов, снабжения, маршрута или материалов."));return
      game.money-=amount*20;open("computer","Бойцы направлены в район."),reason)
    if not s.hostile("player",t.owner):
     row(list,"Доставить Трампа в штаб",func():
      if game.strategy.escort(selected):game.resume()
      else:open("computer","Встаньте рядом с Трампом. Устраните враждебную охрану или договоритесь о доступе."))
   elif s.hostile("player",t.owner):muted(list,"Владелец враждебен. Для этих команд нужны мирные отношения.")
   elif admin_section=="supply":
    section(list,"Перевозка людей и ресурсов")
    for role in ["supply","infantry"]:
     var models=preload("res://scripts/strategy/war_balance.gd").MODELS
     if not models.has(t.owner+"_"+role):continue
     var spec=models[t.owner+"_"+role];var b=s.factions[t.owner]
     var reason:="Не хватает ресурсов фракции" if b.cash<spec.cash or b.wood<spec.wood or b.industry<spec.industry else ""
     action(list,"%s\nИз казны: $%d · дерево %d · пром. %d"%[VEHICLE_NAMES.get(spec.name,spec.name),spec.cash,spec.wood,spec.industry],func():
      var id=s.fleet.buy(selected,role);open("computer","Транспорт приобретён." if id!="" else fleet_error(s.fleet.last_error,"Не удалось купить транспорт.")),reason)
    row(list,"Отправить снабжение сюда · $35 из казны",func():
     var delivery=""
     for source in s.territories.values():
      if source.owner==t.owner and source.id!=t.id:
       delivery=s.dispatch_supply(source.id,t.id,t.owner)
       if delivery!="":break
     open("computer","Конвой направлен в район." if delivery!="" else fleet_error(s.fleet.last_error,"Нет свободного конвоя, припасов или дружественного маршрута.")))
    section(list,"Транспорт района");row(list,fleet_text(selected))
   else:
    section(list,"Строительство и ремонт")
    muted(list,"Вклад игрока — $50 при строительстве. Остальное оплачивает фракция.")
    for kind in s.BUILDINGS:
     var spec=s.BUILDINGS[kind];var b=s.factions[t.owner]
     var reason:="Нужно $50 из кошелька" if game.money<50 else "Нет ресурсов фракции" if b.cash<spec.cash or b.wood<spec.wood else "Уже строится объект" if not t.queue.is_empty() else "Нет места для стройки" if not t.buildable else "Максимальный уровень" if s.level(t,kind)>=3 else ""
     action(list,"%s · ур. %d → %d\nКазна $%d · дерево %d"%[BUILD_NAMES[kind],s.level(t,kind),s.level(t,kind)+1,spec.cash,spec.wood],func():
      if game.money>=50 and s.build(selected,kind,t.owner):game.money-=50;s.reward(t.owner,"build-"+selected+kind+str(s.level(t,kind)),5);open("computer","Строительство началось.")
      else:open("computer","Нет материалов, места или свободной очереди."),reason)
    row(list,"Ремонт укрепления / штаба · $40 / $60 из казны",func():
     if s.repair(selected,t.owner):
      for id in s.contracts.accepted:
       if s.contracts.accepted[id].territory==selected:s.contracts.contribute(id)
     if t.base_hp<400 and s.factions[t.owner].cash>=60:s.factions[t.owner].cash-=60;t.base_hp=400
     open("computer"))
 elif tab=="news":
  live_label=row(summary,live_text())
  feed_label=row(list,"")
 else:
  live_label=row(summary,live_text())
  for f in s.FACTIONS:
   row(list,"Внести $40 · "+faction_name(f),func():
    if game.money<40:open("orders","Нужно $40.");return
    game.money-=40;s.factions[f].cash+=40;s.reward(f,"donation-"+f+str(int(s.time/300)),8);open("orders","Вклад принят."))
  section(list,"ДОСТУПНЫЕ ЗАДАНИЯ")
  var offers:Array=s.contracts.offers(s)
  if offers.is_empty():row(list,"Новых заданий пока нет.")
  for offer in offers:row(list,"%s · $%d\n%s · %s"%[CONTRACT_NAMES.get(offer.kind,offer.kind),offer.reward,faction_name(offer.faction),words(s.place(offer.territory))],func():s.contracts.accept(offer);open("orders","Поручение принято."))
  section(list,"ПРИНЯТЫЕ ПОРУЧЕНИЯ")
  for id in s.contracts.accepted:
   var m=s.contracts.accepted[id]
   if s.rewards.has("contract-"+id):continue
   row(list,"Получить $%d · %s\n%s"%[m.reward,CONTRACT_NAMES.get(m.kind,m.kind),words(s.place(m.territory))],func():
    var reward=s.contracts.claim(s,id);game.money+=reward;open("orders","Получено $%d."%reward if reward>0 else "Не выполнены условия поручения или не хватает средств у фракции."))
  section(list,"КРУПНЫЕ ПРОЕКТЫ")
  muted(list,"Великая бобровая плотина: "+("построена" if s.achievements.has("great-dam") else "требуются три укреплённых района Бобров."))
  row(list,"Великая плотина · $500 + 500 дерева",func():
   var forts=0
   for t in s.territories.values():
    if t.owner=="beaver" and s.level(t,"fort")>0:forts+=1
   if not s.achievements.has("great-dam") and forts>=3 and game.money>=500 and s.factions.beaver.wood>=500:game.money-=500;s.factions.beaver.wood-=500;s.achievements["great-dam"]=true;s.event("Great Beaver Dam completed.")
   open("orders"))
 view.return_button("В АДМИНИСТРАЦИЮ" if game.administration_open else "В ИГРУ")
 refresh(1)
func fleet_error(err:String,fallback:String)->String:
 return {"Parking is full":"Стоянка заполнена.","Insufficient faction resources":"Не хватает ресурсов фракции."}.get(err,fallback)
func faction_name(id:String)->String:
 return {"redneck":"Лесорубы","beaver":"Бобры","spacex":"SpaceX","outcast":"Изгои","neutral":"Нейтральная территория"}.get(id,id)

func toggle_map_details():
 map_expanded=not map_expanded
 map_details_button.text="Свернуть подробности" if map_expanded else "Подробности района"
 details_scroll.scroll_vertical=0;refresh(1)

func select_map_province(id:String):
 selected=id
 if is_instance_valid(map_details_button):map_details_button.show()
 details_scroll.show();legend_scroll.hide()
 details_scroll.scroll_vertical=0
 map_heading.clip_text=true;map_heading.size=Vector2(427,35)
 map_heading.text="Нейтральное кольцо" if id=="frontier" else game.strategy.state.place(id).replace("province","район")
 map_heading.modulate=Color.WHITE if id=="frontier" else Color(game.strategy.state.COLORS[game.strategy.state.territories[id].owner]).lightened(.46)
 map_commands.disabled=id=="frontier" or not game.can_issue_civic_orders()
 map_commands.text="Команды" if not map_commands.disabled else "В администрации"
 map_commands.add_theme_font_size_override("font_size",13 if map_commands.disabled else 16)
 refresh(1)

func show_legend():
 if legend_scroll.visible:select_map_province(selected);return
 details_scroll.hide();legend_scroll.show()
 if is_instance_valid(map_details_button):map_details_button.hide()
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
 for entry in [["player","Игрок"],["target","Цель"],["hq","Штаб провинции"],["police","Полицейское управление"],["hospital","Больница"],["civil_admin","Администрация"],["home","Мой дом"],["battle","Активный бой · таймер рядом"],["attacker","Атакующая сторона"],["defender","Обороняющаяся сторона"],["reserve","Маршрут подкрепления"],["supply","Конвой снабжения"],["service","Заведение"],["open","Продавец работает"],["closed","Продавец недоступен"],["resident","Житель"]]:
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

func computer(id):
 selected=id;admin_section="military";open("computer")

func fleet_text(zone)->String:
 var s=game.strategy.state;var text="ТРАНСПОРТ
"
 for v in s.fleet.vehicles.values():
  if v.home!=zone:continue
  text+="%s · %s · прочность %d · пассажиров %d
"%[VEHICLE_NAMES.get(s.fleet.model(v).name,s.fleet.model(v).name),state_name(v.status),v.hp,v.passengers.size()]
 return text+"
"
func guard_dialogue(zone,message=""):
 game.controls.reset();game.mode="strategy";view.map_open=false;view.clear_panel();current_tab="guard";selected=zone;guard_message=message;live_label=null;feed_label=null
 var s=game.strategy.state
 view.title("Пограничный патруль")
 live_label=row(view.scroll_column(Rect2(28,88,424,390)),live_text())
 view.button(view.panel,"Покинуть территорию",Vector2(484,88),Vector2(448,56),game.resume)
 view.button(view.panel,"Договориться о проходе",Vector2(484,158),Vector2(448,56),func():
  if s.security.negotiate(zone):game.resume()
  else:guard_dialogue(zone,"Бесплатный проход отклонён. Можно купить пропуск, если не было нападения."))
 view.button(view.panel,"Пропуск на 5 минут · $35",Vector2(484,228),Vector2(448,56),func():
  if s.security.pay(zone,game.money):game.money-=35;game.resume()
  else:guard_dialogue(zone,"Недостаточно денег или действует розыск за нападение."))
 view.button(view.panel,"Игнорировать предупреждение",Vector2(484,298),Vector2(448,56),game.resume)
