extends SceneTree
# Production job screens, live police vehicle, real disk save and player death.
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/jobs/catalog.gd")
const Dispatch=preload("res://scripts/strategy/civic_dispatch.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const SLOT="user://civic-jobs-en-route-test.dat"
var g
var b
var failures:=0
var checks:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
 return ok
func button(node:Node,prefix:String)->Button:
 if node is Button and node.visible and node.text.begins_with(prefix):return node
 for c:Node in node.get_children():
  var found:=button(c,prefix)
  if found:return found
 return null
func click(target:Button)->void:
 var at:=target.get_global_rect().get_center()
 for pressed:bool in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=at
  root.push_input(event,true)
  await process_frame
func press(prefix:String)->bool:
 var target:=button(g.view.panel,prefix)
 if not check(target!=null and not target.disabled,"live button: "+prefix):return false
 await click(target)
 return true
func move_at(point:Vector2)->void:
 g.player.position=point;g.level.stream_at(point,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0;b.timer=0.0
 await physics_frame;await process_frame
func start_shift()->bool:
 g.show_screen("paused");await process_frame
 if not await press("РАБОТА"):return false
 if button(g.view.panel,"Все вакансии") and not await press("Все вакансии"):return false
 if not await press("Курьер"):return false
 if button(g.view.panel,"Показать направление"):
  if not await press("Показать направление"):return false
  var site:Dictionary=b.resolve(b.route)
  if not check(not site.is_empty(),"job offers an existing destination"):return false
  await move_at(site.approach)
  if not check(b.badge.visible,"street heading turns into the work button"):return false
  await click(b.badge)
 if not await press("Забрать посылки"):return false
 return check(b.contract.get("id","")=="courier" and b.contract.shift.orders.size()==2,"first courier hire at the actual employer")
func dispatch_setup() -> Array:
 var s=g.strategy.state
 var rt=g.strategy
 for v:Dictionary in s.fleet.vehicles.values():
  if not v.has("station"):continue
  var nearby:Array=s.fleet.available(v.home,"supply")
  if nearby.is_empty():continue
  var target:Dictionary=nearby[0]
  var distance:float=v.position.distance_to(target.position)
  if distance>430 and distance<850 and s.territories[v.home].militia.size()>=4:return [v,target]
 return []
func count_records(state,crew:Array,wanted:int)->bool:
 var index:Dictionary={}
 for v:Dictionary in state.fleet.vehicles.values():
  for r:Dictionary in v.get("officers",[]):index[r.id]=int(index.get(r.id,0))+1
 for province:Dictionary in state.territories.values():
  for r:Dictionary in province.militia:index[r.id]=int(index.get(r.id,0))+1
 return crew.all(func(id):return index.get(id,0)==wanted)
func _run()->void:
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;b=g.work_board
 if not await start_shift():quit(1);return
 var first:Dictionary=b.contract.shift.orders[0]
 if not await press("Идти к получателю"):quit(1);return
 await move_at(b.resolve(first.site).approach)
 await click(b.badge)
 g.money=99;g.set_immortal(true)
 if not await press("Передать: "+Catalog.CARGO[first.cargo]):quit(1);return
 if not check(b.contract.shift.orders[0].delivered and not b.contract.shift.orders[1].delivered and g.money==99,"one real handoff leaves one sealed parcel and no payment"):quit(1);return
 b.leave()
 var contract:Dictionary=b.contract.duplicate(true)
 var fixture:=dispatch_setup()
 if not check(fixture.size()==2,"staged patrol car and valid parked target exist"):quit(1);return
 var car:Dictionary=fixture[0];var target:Dictionary=fixture[1]
 var station_at:Vector2=car.position
 var vid:String=car.id;var zone:String=car.home;var f:String=car.faction
 var s=g.strategy.state
 await move_at(target.position+Vector2(0,122));g.strategy.update_transport()
 await physics_frame;await physics_frame
 var shot=g.launch(g.player.position+Vector2.UP*29,Vector2.UP,"log",true,"player",g.player)
 if shot!=null:shot.damage_override=1000
 for i in range(90):
  if target.status=="Destroyed":break
  await physics_frame
 if not check(target.status=="Destroyed" and s.civic_law.level(f)==1,"destroying a parked vehicle initiates a real dispatch"):quit(1);return
 for i in range(600):
  if car.status=="Traveling" and car.position.distance_to(station_at)>110.0:break
  await physics_frame
 var crew:Array=car.passengers.duplicate()
 if not check(car.status=="Traveling" and crew.size()==3 and count_records(s,crew,1),"save occurs inside a moving 3-officer pursuit; crew stored once aboard"):quit(1);return
 var journey:Vector2=car.position
 var saved_warrant:int=s.civic_law.level(f)
 var store=Save.new()
 if not check(store.save_game(g,SLOT)==OK,"campaign serializes in the middle of physical police response"):quit(1);return
 g.money=1;b.interrupt_shift("QA — temporary unsaved override")
 if not check(store.load_game(g,SLOT)==OK,"disk reload accepts jobs plus real police passengers"):quit(1);return
 s=g.strategy.state
 car=s.fleet.vehicles.get(vid,{})
 if not check(not car.is_empty() and car.status=="Traveling" and car.position.distance_to(journey)<12.0 and car.passengers==crew,"same vehicle, route position and exact crew reappear"):quit(1);return
 check(count_records(s,crew,1) and s.civic_law.level(f)==saved_warrant,"restored serials have one owner and wanted level survives")
 check(b.contract==contract and g.money==99,"same contract, one delivered parcel, original wallet restored")
 for i in range(1600):
  if not car.has("officers"):break
  await physics_frame
 check(not car.has("officers") and car.passengers.is_empty() and count_records(s,crew,1),"the restored original crew unloads exactly once")
 check(crew.all(func(id):return s.territories[zone].militia.any(func(r):return r.id==id)),"all three original officers return to the active station roster")
 for i in range(90):
  if crew.all(func(id):return is_instance_valid(g.strategy.soldiers.get(id))):break
  await physics_frame
 check(crew.all(func(id):return is_instance_valid(g.strategy.soldiers.get(id))),"restored crew materializes while responding")
 check(s.civic_law.encounter(f).kind=="combat","real destructive shot correctly skips the fine dialogue")
 # A separate cooperative case exercises fine and surrender. The armed
 # response above must never offer either option.
 s.clear_player_warrants()
 s.record_player_crime(zone,"trespass",true,false,f,"qa-jobs-cooperative")
 Dispatch._dialogue(g,f,s.civic_law.encounter(f))
 await process_frame
 if not await press("Оплатить штраф"):quit(1);return
 check(g.money==59 and s.civic_law.level(f)==0 and b.contract==contract,"ordinary fine clears only the case and keeps the unpaid shift and partial delivery")
 s.record_player_crime(zone,"trespass",true,false,f,"qa-jobs-unavailable")
 var closed:Array[Dictionary]=[]
 for province:String in s.civic_sites:
  if s.territories[province].owner!=f:continue
  var site:Dictionary=s.civic_sites[province].get("police",{})
  var portal:Dictionary=g.building_portals.by_id.get(site.get("id",""),{})
  if portal.is_empty():continue
  closed.append(portal.building);portal.building.destroyed=true
 Dispatch._dialogue(g,f,s.civic_law.encounter(f));await process_frame
 if not await press("Сдаться"):quit(1);return
 check(g.mode=="dialogue" and b.contract==contract and s.civic_law.level(f)==1 and g.money==59,"no functioning station preserves unfinished job, warrant and wallet")
 var reason:bool=g.view.panel.get_children().any(func(n):return n is Label and "Нет доступного участка" in n.text)
 check(reason,"dialogue explains why surrender did not complete")
 for site:Dictionary in closed:site.erase("destroyed")
 if not await press("Сдаться"):quit(1);return
 check(g.mode=="building" and g.active_portal.get("kind")=="police" and s.civic_law.level(f)==0,"successful arrest clears the case inside the station")
 check(b.contract.is_empty() and b.last_receipt.contains("Арест") and g.money==59,"successful arrest alone interrupts shift without paying or fining")
 b.interrupt_shift("повтор")
 check(b.last_receipt.contains("Арест") and g.money==59 and b.completed.get("courier",0)==0,"duplicate event cannot settle or interrupt the finished transition again")
 if g.mode=="building":g._close_separate()
 if not await start_shift():quit(1);return
 b.leave()
 var wage_before:int=g.money
 g.set_immortal(false);g.player.hit_grace=0.0;g.player.damage(g.player.max_hp+1)
 await process_frame;await process_frame
 check(g.mode=="dead" and b.contract.is_empty() and g.money==wage_before and b.last_receipt.contains("гибель"),"actual player death ends new unfinished shift with no payout")
 print("Civic × jobs: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
