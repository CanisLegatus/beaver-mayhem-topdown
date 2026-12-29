extends Node
## One career per campaign. No actor, timers, routes or viewport per workplace.
## Only the current shift owns state; earning and clearing it are one operation.
const UNITS_PER_METRE=18.0 # Same scale as transit/bus_surface.gd.
const C=preload("res://scripts/jobs/catalog.gd")
const Worksites=preload("res://scripts/jobs/worksites.gd")
const ResumePolicy=preload("res://scripts/jobs/resume_policy.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const GuardPayroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const GuardSupply=preload("res://scripts/jobs/guard_supply.gd")
const CardStore=preload("res://scripts/cards/shared/store.gd")
const Freecell=preload("res://scripts/jobs/freecell.gd")
const Courier=preload("res://scripts/jobs/courier.gd")
const CourierGuidance=preload("res://scripts/jobs/courier_guidance.gd")
const Craft=preload("res://scripts/jobs/craft.gd")
const Services=preload("res://scripts/jobs/services.gd")
const Yard=preload("res://scripts/jobs/yard.gd")
const Depot=preload("res://scripts/jobs/warehouse.gd")
const L=preload("res://scripts/jobs/retail_ledger.gd")
const Market=preload("res://scripts/jobs/market.gd")
const Screen=preload("res://scripts/jobs/screen.gd")
var game
var guard_room=""
var guard_stock:=GuardSupply.fresh()
var card_games:=CardStore.fresh()
var _intellectual_fixture:Dictionary=preload("res://scripts/intellectual/shared/store.gd").fresh()
var _reading_migrated:=false
var hiring:Array=C.HIRING
var badge:Button
var screen
var contract={}
var serial=0
var completed={}
var records={}
var stores={}
var timer=0.0
var route=""
var offer=""
var last_receipt=""
var courier_navigation:Dictionary={}
var sparse_worksites:=false
var worksites:Dictionary={}

func setup(owner)->void:
 game=owner
 badge=game.view.hud.action("",Rect2(0,104,300,49),open,true)
 badge.add_theme_font_size_override("font_size",15)
 badge.name="WorkContext";badge.hide()
 badge.focus_mode=Control.FOCUS_NONE

func prepare_worksites()->void:
 sparse_worksites=Worksites.enabled(game.level.model)
 worksites=Worksites.build(game) if sparse_worksites else {}

func hires_at(id:String,p:Dictionary)->bool:
 return C.accepts(id,p) and (not sparse_worksites or worksites.get(p.id,"")==id)

func reset_state()->void:
 guard_room=""
 guard_stock=GuardSupply.fresh()
 card_games=CardStore.fresh()
 _reading_migrated=false
 serial=0;completed={};records={};stores={};contract={};route="";offer="";last_receipt=""
 clear_view()
 badge.hide()

func snapshot()->Dictionary:
 var active=contract.duplicate(true)
 if active.get("id")=="clerk":
  for key in ["stock","reserve","ledger"]:active.shift.erase(key)
 return {"schema":1,"stores":stores.duplicate(true),"guard_stock":guard_stock.duplicate(true),"card_games":card_games.duplicate(true),"records":records.duplicate(true),"serial":serial,"active":active,"completed":completed.duplicate(true),"offer":offer,"route":route}

func interrupt_shift(reason:String)->void:
 if contract.is_empty():return
 contract={};last_receipt="Смена прервана: "+reason
 badge.hide()
 if game.mode=="jobs":leave()

func address_key(p:Dictionary)->Array:
 if p.is_empty():return []
 return [p.kind,p.role,p.door,p.cell]

func restore(data:Variant)->void:
 reset_state()
 if not data is Dictionary or data.get("schema")!=1:return
 guard_stock=GuardSupply.restore(data.get("guard_stock"))
 card_games=CardStore.restore(data.get("card_games"))
 if data.get("serial") is int and data.serial>=0 and data.serial<1000000000:serial=data.serial
 if data.get("completed") is Dictionary:
  for id in C.LIST:
   var count=data.completed.get(id)
   if count is int and count>0 and count<=serial:completed[id]=count
 if data.get("stores") is Dictionary:
  for site in data.stores:
   var d=data.stores[site]
   if not site is String or not L.valid(d):continue
   if d.get("address")!=address_key(game.building_portals.at(site)):continue
   if not d.get("stamp") is float or not is_finite(d.stamp):continue
   stores[site]=d.duplicate(true)
 if data.get("records") is Dictionary:
  for i in Depot.COUNT:
   var entry=data.records.get(i)
   if not entry is Array or entry.size()!=3:break
   if not entry[0] is int or not entry[1] is int or entry[0]<1 or entry[0]>entry[1] or entry[2] not in [1,2,3]:break
   records[i]=entry.duplicate()
 if data.get("offer") is String and data.offer in hiring and data.get("route") is String:
  if C.accepts(data.offer,game.building_portals.at(data.route)):
   offer=data.offer;route=data.route
 var a=data.get("active")
 if not a is Dictionary or not C.LIST.has(a.get("id","")) or serial<=0 or not a.get("number") is int:return
 if not a.get("shift") is Dictionary or not a.get("site") is String or a.get("number")!=serial:return
 if not a.has_all(["variant","debit"]):return
 if a.shift.is_empty() or not a.variant is int or a.variant<0 or a.variant>=10000:return
 if not a.debit is int or a.debit<0 or a.debit>1000000:return
 if not C.accepts(a.id,game.building_portals.at(a.site)):return
 var signature=address_key(game.building_portals.at(a.site))
 if signature.is_empty() or signature!=a.get("address",[]):
  last_receipt="Смена закрыта: место работы изменилось.";return
 if a.id in ["clerk","courier","loader","guard"] and not ResumePolicy.preflight(a.id,a.shift):return
 if a.id=="courier":
  if not Courier.valid_save(a.shift,func(id):return address_key(game.building_portals.at(id))):return
 elif a.id=="guard":
  if not Freecell.valid(a.shift) or a.shift.variant!=a.variant or not Night.valid(a.shift.get("night"),a.shift.get("night",{}).has(GuardPayroll.KEY)):return
  if a.shift.night.has(GuardPayroll.KEY) and not GuardPayroll.valid_deal(a.shift):return
  a=a.duplicate(true)
  a.shift.night.delivery=GuardSupply.restore_order(a.shift.night.get("delivery"),guard_stock,float(a.shift.night.seconds))
 elif a.id not in ["clerk","loader"] and (not ResumePolicy.accepts(a.id,a.shift) or a.shift.n!=a.variant):return
 elif a.id=="clerk":
  if not stores.has(a.site):return
  a=a.duplicate(true)
  _bind_shop(a.shift,stores[a.site])
  if not Market.valid(a.shift):return
 elif a.id=="loader" and (not Depot.valid_saved(a.shift,a.variant) or a.shift.level>last_level()):return
 contract=a.duplicate(true)
 if a.id=="clerk":_bind_shop(contract.shift,stores[a.site])
 route="";offer=""

func resolve(id:String)->Dictionary:
 var p=game.building_portals.resolve(game.level,id)
 if p.is_empty():return {}
 var state=game.strategy.state
 var f=str(state.territories.get(p.province,{}).get("owner",p.faction))
 if not state.civic_law.may_use_services(f) or not state.civic_law.may_enter(f):return {}
 var city=game.level.model.civilians
 if city.service_posts.has(p.id) and not city.counter_open(state.time):return {}
 return p

func distance(p:Dictionary)->int:
 return roundi(game.player.position.distance_to(p.approach))

func at_site(p:Dictionary)->bool:
 if p.is_empty() or game.player.dead or game.inventory.reviving>0:return false
 if not guard_room.is_empty():return p.id==guard_room and game.mode=="jobs" and is_instance_valid(game.preserved_panel) and game.active_portal.get("id")==guard_room
 var pos:Vector2=game.player.position
 return pos.distance_to(p.approach)<58 and (pos-p.door).dot(p.normal)>=0 and game.line_clear(pos,p.approach)

func jobs_here(site:Dictionary)->Array:
 var result=[]
 if site.is_empty():return result
 for id in hiring:
  if hires_at(id,site):result.append(id)
 return result

func vacancies()->Dictionary:
 if sparse_worksites:
  var result={}
  for id:String in hiring:
   var p:=nearest(id,game.player.position)
   if not p.is_empty():result[id]=p
  return result
 # One shared distance ordering on open, never in the HUD refresh.
 var relevant={}
 for id in hiring:
  for kind in C.LIST[id][2]:
   if not relevant.has(kind):relevant[kind]=[]
   relevant[kind].append(id)
 var rows=[]
 for p in game.building_portals.query(relevant.keys(),relevant.keys()):
  if p.building.get("destroyed",false):continue
  if not (relevant.has(p.kind) or relevant.has(p.role)):continue
  rows.append([game.player.position.distance_squared_to(p.approach),p])
 rows.sort_custom(func(a,b):return a[0]<b[0])
 var result={}
 for row in rows:
  var p=row[1]
  var live=null
  for key in [p.kind,p.role]:
   for id in relevant.get(key,[]):
    if result.has(id):continue
    if live==null:live=resolve(p.id)
    if not live.is_empty() and C.accepts(id,live):result[id]=live
  if result.size()==hiring.size():break
 return result

func nearest(id:String,origin:Vector2,exclude:Array=[])->Dictionary:
 # Scan only on an explicit player request. Resolve in distance order:
 # testing clearance for every storefront would hit the physics budget.
 var shortlist=[]
 if sparse_worksites and id!="client":
  for address:String in worksites:
   if worksites[address]!=id or address in exclude:continue
   var p:Dictionary=game.building_portals.at(address)
   if p.is_empty() or p.building.get("destroyed",false):continue
   shortlist.append([origin.distance_squared_to(p.approach),p.id])
  shortlist.sort_custom(func(a,b):return a[1]<b[1] if a[0]==b[0] else a[0]<b[0])
  for item in shortlist:
   var live:=resolve(item[1])
   if not live.is_empty():return live
  return {}
 var types:Array=["house","cabin","lodge","cottage","farmhouse","izba","mansion","bunkhouse","tavern","workshop","hospital"] if id=="client" else C.LIST[id][2]
 for p in game.building_portals.query(types,[] if id=="client" else types):
  if p.id in exclude or p.building.get("destroyed",false):continue
  if id=="client":
   if not p.kind in ["house","cabin","lodge","cottage","farmhouse","izba","mansion","bunkhouse","tavern","workshop","hospital"]:continue
   if origin.distance_squared_to(p.approach)<230*230:continue
  elif not C.accepts(id,p):continue
  shortlist.append([origin.distance_squared_to(p.approach),p.id])
 shortlist.sort_custom(func(a,b):return a[0]<b[0])
 for item in shortlist:
  var live=resolve(item[1])
  if not live.is_empty():return live
 return {}

func _process(dt:float)->void:
 if game.mode=="jobs":
  badge.hide()
  return
 if game.mode=="dead" or (is_instance_valid(game.player) and game.player.dead):interrupt_shift("гибель")
 if game.mode!="playing":
  badge.hide();return
 timer-=dt
 if timer>0:return
 timer=.12
 badge.position=Vector2((game.view.hud.width-300)*.5,102)
 var id=destination()
 var delivery_font:=17 if contract.get("id","")=="courier" else 23
 if badge.get_theme_font_size("font_size")!=delivery_font:badge.add_theme_font_size_override("font_size",delivery_font)
 if id=="":
  var site=game.nearby_building()
  badge.visible=not site.is_empty() and not jobs_here(site).is_empty() and at_site(resolve(site.id))
  if badge.visible:badge.text="Работа • "+site.label
  return
 badge.show()
 var p=resolve(id)
 if p.is_empty():
  badge.text="Адрес недоступен • К смене";return
 var delta:Vector2=p.approach-game.player.position
 var arrow=["→","↘","↓","↙","←","↖","↑","↗"][posmod(roundi(delta.angle()*4/PI),8)]
 var label=C.title(offer if contract.is_empty() else contract.id)
 if not contract.is_empty() and contract.id=="courier":
  var order=contract.shift.orders[contract.shift.target]
  var left=ceili(order.deadline-game.elapsed)
  label="%s • %s"%[C.NAMES[order.person],str(left)+" с" if left>=0 else "опоздал"]
  if at_site(p):badge.text="На месте • "+label;return
  var nav:=courier_route(p)
  if nav.is_empty():badge.text="Нет прохода • К накладной";return
  var maneuver:=CourierGuidance.next(game.player.position,nav)
  var estimate:=CourierGuidance.estimate(game.player.position,nav,order.deadline,game.elapsed)
  badge.text="%s %s · %d м\n%s · %s"%[maneuver.arrow,maneuver.kind,maneuver.metres,C.NAMES[order.person],CourierGuidance.clock(estimate)]
  return
 badge.text=("%s  %s  ·  %d м"%[arrow,label,ceili(delta.length()/UNITS_PER_METRE)]) if not at_site(p) else "На месте • "+label

func courier_route(p:Dictionary,refresh:=false)->Dictionary:
 if p.is_empty() or not courier_address_problem(p.id).is_empty():return {}
 var pos:Vector2=game.player.position
 var cache:=courier_navigation
 var now:float=game.elapsed
 if not refresh and cache.get("id","")==p.id:
  var leg:Dictionary=cache.leg
  if leg.is_empty():
   if absf(now-float(cache.time))<.8 and pos.distance_squared_to(cache.origin)<130.0*130.0:return {}
  else:
   var path:PackedVector2Array=leg.path
   while path.size()>1 and pos.distance_squared_to(path[0])<(17.0*17.0 if leg.local else 52.0*52.0):
    cache.progress=path[0];path.remove_at(0)
   leg.path=path
   var first:Vector2=path[0]
   var foot:Vector2=Geometry2D.get_closest_point_to_segment(pos,cache.progress,first)
   var s=game.strategy.state
   var nearby_target:bool=game.level.loaded.has(Vector2i((Vector2(p.approach)/800.0).floor()))
   if absf(now-float(cache.checked))>=1.0:
    cache.checked=now
    cache.access=Courier.route_safe(s,pos,path,Courier.open_zones(s,pos))
   var reached_leg:bool=leg.get("partial",false) and pos.distance_squared_to(path[-1])<75.0*75.0
   if cache.access and not reached_leg and pos.distance_squared_to(foot)<155.0*155.0 and (leg.local or not nearby_target):
    if not leg.local and absf(now-float(cache.local_checked))>.55 and first.distance_squared_to(pos)<1000.0*1000.0:
     cache.local_checked=now
     var connector:=Courier.local(game.level,pos,first)
     if not connector.is_empty() and connector.size()>1:
      leg.path=connector+path.slice(1)
      cache.progress=pos
    leg.length=CourierGuidance.distance_left(pos,leg)
    return leg
 var ready:=Courier.route(self,pos,p.approach)
 courier_navigation={"id":p.id,"origin":pos,"leg":ready,"time":now,"checked":now,"local_checked":now,"progress":pos,"access":true}
 return ready

func courier_address_problem(id:String)->String:
 var p:Dictionary=game.building_portals.at(id)
 if p.is_empty():return "Адрес недоступен"
 var s=game.strategy.state
 var t:Dictionary=s.territories.get(p.province,{})
 if t.get("status")=="Contested" or not s.assault_at(p.province).is_empty():return "Бой у адреса"
 var f:=str(t.get("owner",p.faction))
 if not s.civic_law.may_enter(f) or not s.civic_law.may_use_services(f):return "Сектор закрыл доступ"
 if resolve(id).is_empty():return "Вход закрыт"
 return ""

func destination()->String:
 if contract.is_empty():return route
 if contract.id!="courier":return contract.site
 var s=contract.shift
 return s.orders[s.target].site

# Query the actual registered destination, even if its door currently closed.
# Static world address lookup is cheap; no pathfinder in the map/cockpit draw loop.
func navigation_target()->Dictionary:
 var id:=destination()
 if id.is_empty() or not is_instance_valid(game.level):return {}
 var p:Dictionary=game.building_portals.at(id)
 if p.is_empty():return {}
 var label:=C.title(offer if contract.is_empty() else contract.id)
 if not contract.is_empty() and contract.id=="courier":
  label="Курьер · "+str(C.NAMES[contract.shift.orders[contract.shift.target].person])
 return {"id":id,"position":Vector2(p.approach),"label":label,"active":not contract.is_empty()}

func navigation_caption(origin:Vector2)->String:
 var target:=navigation_target()
 if target.is_empty():return ""
 var d:Vector2=target.position-origin
 var arrow:String=["→","↘","↓","↙","←","↖","↑","↗"][posmod(roundi(d.angle()*4/PI),8)]
 return ("На месте · "+str(target.label)) if d.length()<58. else "%s  %s  ·  %d м"%[arrow,target.label,ceili(d.length()/UNITS_PER_METRE)]

# Physical nearest metro entrance, not the geographically nearest stop name
# to the player. Ties use stable stop IDs. Bus stops aren't candidates.
func nearest_metro(p:Dictionary)->Dictionary:
 if p.is_empty() or game.transit_network==null:return {}
 var best:Dictionary={};var d:=INF;var origin:Vector2=p.approach
 for stop:Dictionary in game.transit_network.stops:
  if stop.mode!="metro":continue
  var xy:Vector2=stop.get("street_entrance",stop.position)
  var dist:=xy.distance_squared_to(origin)
  if dist<d or (dist==d and str(stop.id)<str(best.get("id",""))):
   best=stop;d=dist
 return best

func metro_caption(p:Dictionary)->String:
 var stop:=nearest_metro(p)
 return "" if stop.is_empty() else "м. "+str(stop.name)

func gesture_token()->Array:
 # Rendered captions tick each second. Use the actual shift / target / job
 # entrance as the interaction identity so natural countdowns do not cancel.
 if game.mode!="playing":return []
 if not contract.is_empty():
  return ["shift",contract.id,contract.number,destination(),contract.shift.get("target",-1)]
 if not route.is_empty():return ["offer",offer,route]
 var site:Dictionary=game.nearby_building()
 if site.is_empty() or jobs_here(site).is_empty() or not at_site(resolve(site.id)):return []
 return ["site",str(site.id)]

func clear_view()->void:
 if is_instance_valid(screen):
  screen.close_manual()
  if screen.get_parent():screen.get_parent().remove_child(screen)
  screen.queue_free()
 screen=null

func open_inside_guard(portal:Dictionary)->void:
 if game.mode!="building" or portal.get("kind")!="waste_post" or game.active_portal.get("id")!=portal.get("id"):return
 if not is_instance_valid(game.separated) or game.player.dead:return
 var post=resolve(portal.id)
 if post.is_empty() or (contract.is_empty() and not hires_at("guard",post) and not (offer=="guard" and route==portal.id)):
  game.separated.show_note("На полигоне сейчас не нанимают.");return
 if not contract.is_empty() and not (contract.id=="guard" and contract.site==post.id):
  game.separated.show_note("Сначала заверши активную смену.");return
 guard_room=post.id
 game.field_menu(open)
 if not is_instance_valid(screen):guard_room="";game.resume();return
 if contract.is_empty():screen.detail("guard",post)

func open()->void:
 if not game.mode in ["playing","paused"] or game.player.dead:return
 game.controls.reset();game.mode="jobs";game.view.clear_panel()
 screen=Screen.new();screen.board=self;game.view.panel.add_child(screen)
 var p=game.building_portals.nearby(game.level,game.player.position)
 if not contract.is_empty():
  if contract.id=="courier":screen.manifest()
  elif at_site(resolve(contract.site)):
   if contract.id=="clerk":_store(contract.site,contract.variant)
   screen.shift()
  else:screen.summary()
 elif not offer.is_empty():screen.detail(offer,resolve(route))
 elif not p.is_empty() and not jobs_here(p).is_empty():screen.list_jobs(resolve(p.id))
 else:screen.list_jobs({})

func leave()->void:
 if game.mode!="jobs":return
 if is_instance_valid(screen) and is_instance_valid(screen.content) and contract.get("id")=="guard" and screen.page=="shift":
  if is_instance_valid(screen.content.tea):screen.content.tea.save_serving()
 clear_view();guard_room="";timer=0;game.resume()

func back()->void:
 if game.mode!="jobs" or not is_instance_valid(screen):return
 if is_instance_valid(screen.manual):screen.close_manual();return
 if contract.get("id")=="guard" and screen.page=="shift" and contract.shift.night.has(GuardPayroll.KEY):
  if is_instance_valid(screen.content.durak_panel) and screen.content.durak_panel.visible:screen.content.durak_panel.close_game()
  elif screen.content.has_method("close_guard_overlay") and screen.content.close_guard_overlay():pass
  else:screen.content._set_notice("Смена закрывается у терминала, затем выходите через калитку.",screen.content.GOLD)
  return
 if _guard_morning():return
 if screen.page=="guard_reset":screen.shift();return
 if screen.page in ["shift","manifest"]:screen.summary()
 else:leave()

func select(id:String,site:String)->void:
 if not contract.is_empty() or id not in hiring or not hires_at(id,game.building_portals.at(site)):return
 offer=id;route=site
 leave()

func _bind_shop(s:Dictionary,d:Dictionary)->void:
 s.ledger=d;s.stock=d.stock;s.reserve=d.reserve

func _store(site:String,n:int)->Dictionary:
 var signature=address_key(game.building_portals.at(site))
 if not stores.has(site) or stores[site].address!=signature:
  var fresh=L.create(n)
  fresh.address=signature
  fresh.stamp=float(game.elapsed)
  stores[site]=fresh
 var d=stores[site]
 var elapsed=maxf(0.0,game.elapsed-d.stamp)
 # Twenty idle shops cost zero updates until visited again.
 if not d.orders.is_empty():L.advance(d,floori(elapsed/15.0))
 d.stamp=float(game.elapsed)-fmod(elapsed,15.0) if not d.orders.is_empty() else float(game.elapsed)
 return d

func last_level()->int:return mini(Depot.COUNT-1,records.size())

func sign_up(id:String,site:String,level:int=-1)->void:
 if game.mode!="jobs" or not contract.is_empty() or id not in hiring:return
 var p=resolve(site)
 if not C.accepts(id,p) or not at_site(p) or (not hires_at(id,p) and not (offer==id and route==site)):
  screen.detail(id,p);return
 var variant=posmod(hash([game.world_seed,site,id,serial+1]),10000)
 var state={}
 match id:
  "guard":
   state=Night.create_shift(variant,variant)
  "loader":state=Depot.build(variant,last_level() if level<0 else mini(level,last_level()))
  "clerk":state=Market.create(variant,completed.has("clerk"),_store(site,variant))
  "courier":
   courier_navigation={}
   state=Courier.create(self,p,variant,int(completed.get("courier",0)))
   if state.is_empty():
    screen.detail(id,p,"Тут нет доступного маршрута к получателям. Попробуй другую точку выдачи.");return

 if id in Yard.KEYS:state=Yard.create(id,variant)
 elif id in Craft.KEYS:state=Craft.create(id,variant,mini(2,int(completed.get("cleaner",0))))
 elif id in Services.JOB_IDS:state=Services.create(id,variant)
 if state.is_empty():return
 serial+=1
 contract={"site":site,"address":address_key(game.building_portals.at(site)),"number":serial,"id":id,"variant":variant,"shift":state,"debit":0}
 route="";offer=""
 if id=="courier":screen.manifest()
 else:screen.shift()

func abandon()->void:
 if game.mode!="jobs":return
 contract={};offer="";route=""
 leave()

func choose(i:int)->void:
 if game.mode!="jobs" or contract.get("id")!="courier" or not Courier.valid_index(contract.shift,i):return
 var s=contract.shift
 if s.orders[i].delivered:return
 s.target=i;courier_navigation={};leave()

func relocate()->void:
 if game.mode!="jobs" or contract.get("id")!="courier":return
 var s=contract.shift
 var o:Dictionary=s.orders[s.target]
 var live:=resolve(o.site)
 if not live.is_empty() and courier_address_problem(o.site).is_empty() and not courier_route(live,true).is_empty():return
 if o.get("rerouted",false):screen.manifest("Повторная замена недоступна.");return
 var used:Array=s.orders.map(func(order):return order.site)
 used.append(contract.site)
 var pos:Vector2=game.player.position
 var rows:=Courier.candidates(self,pos,used,2500.0)
 for i in range(mini(12,rows.size())):
  var replacement:=resolve(rows[i][1])
  if replacement.is_empty() or not courier_address_problem(replacement.id).is_empty():continue
  var leg:=Courier.route(self,pos,replacement.approach)
  if leg.is_empty():continue
  o.site=replacement.id
  o.deadline=maxf(o.deadline,game.elapsed+float(leg.length)/Courier.PACE+18.0)
  o.address=address_key(game.building_portals.at(replacement.id));o.rerouted=true
  courier_navigation={}
  screen.manifest("Новый получатель подтверждён. Маршрут и срок пересчитаны.");return
 screen.manifest("Нет безопасной замены. Можно сдать заказ позже или закончить без штрафа.")

func post(i:int)->void:
 if game.mode!="jobs" or contract.get("id")!="courier" or not Courier.valid_index(contract.shift,i):return
 var s=contract.shift
 var o:Dictionary=s.orders[s.target]
 if not courier_address_problem(o.site).is_empty() or not at_site(resolve(o.site)) or o.delivered or s.orders[i].delivered:return
 if s.target!=i:
  screen.manifest("Это не мой заказ! Сверь накладную.");return
 var result:=Courier.receive(s,i,game.elapsed)
 if result.is_empty():return
 contract.debit+=int(result.debit)
 courier_navigation={}
 if result.done:
  var number:int=s.orders.size()
  var on_time:int=s.get("on_time",0)
  var bonus:int=s.get("bonus",0)
  if not s.get("intro",true) and on_time==number:bonus+=6
  settle("Посылок %d · вовремя %d / %d · премия $%d"%[number,on_time,number,bonus],bonus)
  return
 screen.manifest("Передано · В сумке %d"%[s.orders.filter(func(order):return not order.delivered).size()])

func move_box(dir:int)->void:
 if game.mode!="jobs" or contract.get("id")!="loader" or screen.page!="shift":return
 var s=contract.shift
 Depot.step(s,dir)
 if Depot.done(s):settle(Depot.summary(s))
 else:screen.depot_refresh(s)

func reset_task()->void:
 if game.mode!="jobs" or contract.is_empty() or contract.id in ["guard","courier"]:return
 var current_job=contract.id
 contract.debit=mini(C.wage(current_job)/2,contract.debit+3)
 if current_job=="loader":contract.shift=Depot.build(contract.variant,maxi(0,contract.shift.level))
 elif current_job=="clerk":contract.shift=Market.create(contract.variant,completed.has("clerk"),_store(contract.site,contract.variant))
 elif current_job in Craft.KEYS:contract.shift=Craft.create(current_job,contract.variant,mini(2,int(completed.get("cleaner",0))))
 elif current_job in Services.JOB_IDS:contract.shift=Services.create(current_job,contract.variant)
 elif current_job in Yard.KEYS:contract.shift=Yard.create(current_job,contract.variant)
 screen.shift()

func action(i:int)->void:
 if game.mode!="jobs" or contract.is_empty() or screen.page!="shift":return
 var id=contract.id
 var s=contract.shift
 if id in Yard.KEYS:Yard.turn(id,s,i)
 elif id in Craft.KEYS:Craft.turn(id,s,i)
 elif id in Services.JOB_IDS:Services.turn(id,s,i)
 else:return
 if s.done:
  if id=="farmer":settle(Services.FarmShift.summary(s));return
  if id=="baker":settle(Craft.Bakery.summary(s));return
  contract.debit+=2*s.errors
  settle("Работа принята. Вычеты за ошибки и задержки: $%d."%mini(C.wage(id)-int(C.wage(id)*.4),contract.debit))
 else:screen.shift()

func sell(command:String,i:int)->void:
 if game.mode!="jobs" or contract.get("id")!="clerk" or screen.page!="shift":return
 var s=contract.shift
 var was=[s.served,s.ledger.serial,s.ledger.orders.size(),s.errors,s.ledger.scanner,s.ledger.rack]
 if s.ledger.orders.is_empty():s.ledger.stamp=float(game.elapsed)
 var feedback=Market.turn(s,command,i)
 if s.served!=was[0]:game.sound.play_sfx("coin")
 elif s.errors>was[3]:game.sound.play_sfx("alert")
 elif s.ledger.serial!=was[1]:game.sound.play_sfx("page")
 elif s.ledger.orders.size()<was[2]:game.sound.play_sfx("unload")
 elif s.ledger.scanner!=was[4] or s.ledger.rack!=was[5]:game.sound.play_sfx("deploy")
 elif command in ["dock","floor"]:game.sound.play_sfx("door")
 elif command=="take":game.sound.play_sfx("use_item")
 elif command=="shelf":game.sound.play_sfx("wood")
 elif command=="scan":game.sound.play_sfx("ui")
 if s.phase=="done":
  contract.debit+=Market.deduction(s)
  settle("Чеки: %d из 6 • выручка: $%d • недовольны: %d • кассовые ошибки: %d"%[s.served,s.till,s.lost.size(),s.errors])
 else:screen.shift(feedback)

func settle(result:String,bonus:=0)->void:
 if game.mode!="jobs" or contract.is_empty() or contract.number!=serial:return
 if not at_site(resolve(destination())):screen.summary();return
 var id=contract.id
 if id=="guard" and contract.shift.night.has(GuardPayroll.KEY):return
 if id=="guard" and (not Freecell.valid(contract.shift) or not _guard_morning() or not Night.valid(contract.shift.night,true)):return
 if id=="clerk" and (contract.shift.phase!="done" or contract.shift.served<Market.TARGET):return
 if id=="loader":
  var s=contract.shift
  if not Depot.done(s):return
  if s.level>=0:
   var best=records.get(s.level,[])
   if best.is_empty() or s.pushes<best[0] or (s.pushes==best[0] and s.steps<best[1]):
    records[s.level]=[s.pushes,s.steps,Depot.medal(s)]
    result+=" Рекорд!"
 if id not in ["courier","clerk","loader","guard"] and not contract.shift.done:return
 var cash=maxi(int(C.wage(id)*.4),C.wage(id)-contract.debit)+clampi(bonus,0,46)
 if id=="farmer":cash=Services.FarmShift.pay(contract.shift,contract.debit)
 elif id=="baker":cash=maxi(0,Craft.Bakery.pay(contract.shift)-contract.debit)
 elif id=="guard":
  var hand=contract.shift
  cash=Night.pay(hand)
  var guard_debt:=mini(cash,int(guard_stock.debt))
  guard_stock.debt-=guard_debt;cash-=guard_debt
  result="09:00 · %d / 52 в домах (%d%%) · $%d\nУнесено мешков: %d × $%d. К выплате: $%d."%[Night.earned_cards(hand),Night.percent(hand),Night.gross(hand),hand.night.lost,Night.PENALTY,cash]
  if guard_debt>0:result+="\nУдержание штрафа за претензию: $%d."%guard_debt
 var counter=int(completed.get(id,0))+1
 completed[id]=counter
 contract={}
 last_receipt="%s • +$%d"%[C.title(id),cash]
 game.money+=cash;game.update_hud()
 if cash>0:game.sound.play_sfx("coin")
 screen.receipt(id,result,cash,counter)


func _guard_morning()->bool:
 return contract.get("id")=="guard" and contract.shift.night.finished

func _settle_guard_terminal(hand:Dictionary)->void:
 var n:Dictionary=hand.night
 var ledger:Dictionary=n[GuardPayroll.KEY]
 if not n.finished or ledger.checkout!="awaiting" or not Freecell.valid(hand) or not Night.valid(n,true) or not GuardPayroll.valid_deal(hand):return
 if not at_site(resolve(destination())) or not screen.content.guard_terminal_reached():return
 # If the service finished just before dawn, close the pending invoice here
 # so ending a shift cannot skip payment. No double charge on a restored save.
 GuardSupply.settle_pest(n,guard_stock,func():return screen.test_guard_wallet if screen.disposable_shift else game.money,func(delta:int)->bool:
  if screen.disposable_shift:screen.test_guard_wallet+=delta
  else:game.money+=delta;game.update_hud()
  return true)
 var payout:=Night.pay(hand)
 var pest_debt:=mini(payout,int(guard_stock.get("pest_debt",0)))
 var debt:=mini(payout-pest_debt,int(guard_stock.debt))
 if not preload("res://scripts/jobs/shift_check_in.gd").finish(n.checkin):return
 ledger.withheld=debt+pest_debt
 ledger.pest_withheld=pest_debt
 guard_stock.pest_debt=int(guard_stock.get("pest_debt",0))-pest_debt
 guard_stock.debt-=debt
 ledger.checkout="dialing"
 ledger.delay=float(1+posmod(hash([n.seed,"guard-checkout-ring-v1"]),10))
 var cash:=Night.pay(hand)
 if screen.disposable_shift:
  screen.test_guard_wallet+=cash
 else:
  completed["guard"]=int(completed.get("guard",0))+1
  last_receipt="%s • +$%d"%[C.title("guard"),cash]
  game.money+=cash;game.update_hud()

func guard_action(command:String)->void:
 if game.mode!="jobs" or contract.get("id")!="guard" or screen.page!="shift":return
 var n:Dictionary=contract.shift.night
 if n.has(GuardPayroll.KEY):
  match command:
   "checkout":_settle_guard_terminal(contract.shift)
   "exit_shift":
    if n[GuardPayroll.KEY].checkout!="receipt" or not screen.content.can_leave_shift():return
    if not is_instance_valid(screen.content.head_look.walk) or not screen.content.head_look.walk.has_crossed_exit():return
    if is_instance_valid(screen.content.tea):screen.content.tea.save_serving()
    contract={}
    leave()
    # Leaving a job entered through the 2D shed must return to the
    # exterior doorstep, not to the hidden duplicate interior.
    if game.mode=="building":game._close_separate()
   "manual":
    if not n.finished:screen.open_manual("guard")
   "back":back()
  return
 if contract.shift.night.get("checkin",{}).get("phase","")=="waiting" and command not in ["manual","back"]:return
 if _guard_morning():
  if command=="morning":
   screen.close_manual();settle("Утренняя ведомость")
  return
 match command:
  "manual":screen.open_manual("guard")
  "back":back()
  "win":return # A deal completed before 09:00 does not end the watch.
  "new":
   if contract.shift.done:
    # Continue on the current table and clock, with no second payout.
    contract.variant=(contract.variant+1)%10000
    var hand:Dictionary=contract.shift
    var watch:Dictionary=hand.night
    watch.solved_deal=true
    hand.merge(Freecell.create(contract.variant),true)
   else:screen.confirm_deal(true)
  "restart":
   if not contract.shift.done:screen.confirm_deal(false)

func guard_deal(fresh:bool)->void:
 if game.mode!="jobs" or contract.get("id")!="guard" or screen.page!="guard_reset" or contract.shift.night.has(GuardPayroll.KEY):return
 if fresh:contract.variant=(contract.variant+1)%10000
 var night=contract.shift.night
 contract.shift=Freecell.create(contract.variant)
 contract.shift.night=night
 screen.shift()

# The city inventory owns books and the single rich reading record. The old
# WorkBoard save field is imported lazily after both save subsystems restore.
func _book_bag():
 if not is_instance_valid(game):return null
 var bag=game.get("inventory")
 return bag if bag!=null and bag.has_method("card_book_progress") else null
func book_take(id:String)->bool:
 var bag=_book_bag()
 return bag!=null and bag.take_card_book(id)
func book_owned(id:String)->bool:
 var bag=_book_bag()
 return bag!=null and bag.owns_card_book(id)
func book_reading()->Dictionary:
 var bag=_book_bag()
 if bag==null:return card_games.get("reading",{}).duplicate(true)
 var canonical:Dictionary=bag.card_book_progress()
 if not _reading_migrated:
  bag.set_card_book_progress(card_games.get("reading",{}))
  if not canonical.is_empty():bag.set_card_book_progress(canonical)
  _reading_migrated=true
 return bag.card_book_progress()
func book_write_reading(value:Dictionary)->void:
 var bag=_book_bag()
 if bag==null:
  card_games.reading=value.duplicate(true);return
 bag.set_card_book_progress(value)
 card_games.reading=bag.card_book_progress()
 _reading_migrated=true

func intellectual_store()->Dictionary:
 var bag=_book_bag()
 return _intellectual_fixture if bag==null else bag.intellectual_games

func intellectual_book_take(id:String)->bool:
 var bag=_book_bag()
 return bag!=null and bag.take_book(id)

func intellectual_selected()->String:
 var bag=_book_bag()
 return "" if bag==null else bag.intellectual_selected
func intellectual_select(id:String)->void:
 var bag=_book_bag()
 if bag!=null:bag.intellectual_selected=id

func intellectual_book_mark(id:String,page:int)->void:
 var bag=_book_bag()
 if bag!=null:bag.mark_book(id,page)
