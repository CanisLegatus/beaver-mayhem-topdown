extends "res://tests/district_centre_route.gd"
const City=preload("res://scripts/strategy/civilian_life.gd")
const Trade=preload("res://scripts/systems/trade.gd")
var tracked_vendor:Dictionary={}
var last:=Vector2.INF
var max_step:=0.
var actor_steps:=0
var missing:=0
var clones:=0

func live_vendor(id:String)->Node2D:
 var match_nodes:Array=[]
 for chunk in g.level.loaded.values():
  for npc in chunk.npcs:
   if is_instance_valid(npc) and not npc.is_queued_for_deletion() and npc.case_id==id:match_nodes.append(npc)
 if is_instance_valid(g.keeper) and not g.keeper.is_queued_for_deletion() and g.keeper.case_id==id:match_nodes.append(g.keeper)
 if match_nodes.size()>1:clones+=1
 return null if match_nodes.is_empty() else match_nodes[0]

func track()->void:
 if tracked_vendor.is_empty():return
 var actor=live_vendor(tracked_vendor.id)
 if actor==null:
  last=Vector2.INF;missing+=1;return
 if last.is_finite():max_step=maxf(max_step,last.distance_to(actor.position))
 last=actor.position;actor_steps+=1

func wait_spot(p:Dictionary,name:String,target:Vector2,budget:=3900)->bool:
 for i in budget:
  if p.position.distance_squared_to(target)<16.0*16.0:
   print("FAIR WALK ",name," target ",target," reached ",p.position," in ",i," frames · ",City.clock_text(g.strategy.state.time))
   return true
  await physics_frame
 print("FAIR WALK ",name," target ",target," stopped at ",p.position," task ",p.get("task")," · ",City.clock_text(g.strategy.state.time))
 return false

func tap(b:Button)->void:
 var point:Vector2=b.get_global_rect().get_center()
 press(point,true,12);await frames(2)
 press(point,false,12);await frames(3)

func buy_btn(node:Node,offer:String)->Button:
 if node is Button and node.is_visible_in_tree() and node.text.begins_with(offer) and "BUY" in node.text:return node
 for child in node.get_children():
  var b:=buy_btn(child,offer)
  if is_instance_valid(b):return b
 return null

func shop_people(portal:Dictionary,id:String)->int:
 return g.building_occupants(portal).filter(func(row):return row.id==id).size()

func _run()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g)
 await process_frame
 var generation:=10 if "--large-district-test" in OS.get_cmdline_user_args() else 9
 if g.level.model.generation!=generation or g.world_seed!=42:g.start_level(42,generation)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var model=g.level.model
 var city=model.civilians
 var plan:Dictionary=model.district_pilot
 var s=g.strategy.state
 var shift:Dictionary=city.market_post
 if not check(not shift.is_empty(),"generated shop active for the fair"):quit(1);return
 var p:Dictionary=city.staff_at(shift.id)
 var portal:Dictionary=g.building_portals.resolve(g.level,shift.id)
 check(city.market_hours()=="12:40–16:20" and portal.kind=="shop","actual market and published fixed window")
 var store:Vector2=city.work_point(p)
 var home:Vector2=city.home_point(p)
 var booth:Vector2=shift.point
 print("FAIR SETUP ",p.id," store ",store," fair ",booth," home ",home," plan ",shift)
 await fixture(plan.plaza.approach)
 await frames(65)
 check(city.storefront(shift.id,s).ready and shop_people(portal,p.id)==1,"daytime main counter starts open with exactly the existing vendor")
 var original:=live_vendor(p.id)
 if not check(is_instance_valid(original),"actual original Node2D actor, not merely a shop status"):quit(1);return
 tracked_vendor=p;physics_frame.connect(track)

 s.time=City.CLOSE-City.OPEN
 var at_night:bool=await wait_spot(p,"shop → home",home)
 check(at_night and city.storefront(shift.id,s).state=="closed" and shop_people(portal,p.id)==0,"regular evening commute, no indoor double")
 s.time=City.DAY+city.commute_start(p)-City.OPEN-.5
 var at_shop:bool=await wait_spot(p,"home → shop",store)
 check(at_shop and live_vendor(p.id)==original,"seller returns to regular work on foot as same live actor")
 for i in 2600:
  if city.storefront(shift.id,s).ready:break
  await physics_frame
 check(city.storefront(shift.id,s).ready and shop_people(portal,p.id)==1,"usual cash register actually staffed before fair")
 s.time=City.DAY+float(shift.depart)-City.OPEN-.5
 check(await walking(plan.market_stall_walk),"player reaches market from actual street on native stick")
 var at_market:bool=await wait_spot(p,"shop → fair",booth)
 check(at_market and live_vendor(p.id)==original and shop_people(portal,p.id)==0,"same NPC walks out to street; indoor representation immediately unavailable")
 for i in 2600:
  if city.fair_status(s).ready:break
  await physics_frame
 await frames(10)
 check(city.fair_status(s).ready and city.storefront(shift.id,s).state=="market" and shop_people(portal,p.id)==0,"fair open; regular counter shows market status without same seller")
 var hud:Button=g.view.hud.interact
 if check(g.nearby_npc()==original and hud.is_visible_in_tree() and "ГОВОРИТЬ" in hud.text,"HUD chooses the actual arrived vendor"):
  await tap(hud)
 check(g.mode=="trade" and g.merchant==original and g.trade_from_building=="","normal shop UI, same physical vendor ID and no stale interior flag")
 var wallet:=100
 g.money=wallet
 var amount:int=Trade.price(g,"damage")
 check(amount>0 and Trade.unavailable(g,"damage").is_empty(),"same stock, permission and normal price")
 if g.mode=="trade":
  var actual:Vector2=original.position
  var recorded:Vector2=p.position
  var qty:int=g.inventory.quantity("damage")
  p.position=booth+Vector2(66.,0.)
  check(not Trade.buy(g,"damage").begins_with("Purchased") and g.money==wallet and g.inventory.quantity("damage")==qty,"fair rejects a stale persisted position while the frozen actor is at the stall")
  p.position=recorded
  original.position=booth+Vector2(60.,0.)
  check(g.player.position.distance_to(original.position)<125. and not Trade.buy(g,"damage").begins_with("Purchased") and g.money==wallet and g.inventory.quantity("damage")==qty,"fair rejects a missing live actor even when record and player proximity pass")
  original.position=actual
  g.trade_from_building=shift.id
  check(not Trade.buy(g,"damage").begins_with("Purchased") and g.money==wallet and g.inventory.quantity("damage")==qty,"an interior counter cannot sell from the live outdoor stall")
  g.trade_from_building=""

 if g.mode=="trade":
  # Re-open to refresh enablement against the test wallet; uses normal touch.
  g.resume();await frames(6);await tap(hud)
  var price_button:=buy_btn(g.view.panel,"$%d "%amount)
  if check(is_instance_valid(price_button),"normal Buy button is visible at the normal price"):
   var qty:int=g.inventory.quantity("damage")
   await tap(price_button)
   check(g.money==wallet-amount and g.inventory.quantity("damage")==qty+1,"real Buy action debit and inventory exactly once")
   print("FAIR SALE ",wallet," -> ",g.money,", item damage grade ",g.inventory.quantity("damage"))
 g.resume()
 var settled:int=g.money
 s.time=City.DAY+float(shift.end)-City.OPEN
 await frames(32)
 check(not city.fair_status(s).ready and city.fair_status(s).state=="closed" and not city.available_here(p,s,booth),"closed sign and no street trade even before physical departure")
 check(Trade.buy(g,"damage")=="Shop is closed." and g.money==settled,"closed fair spends nothing on repeated button path")
 if is_instance_valid(original) and g.nearby_npc()==original and hud.is_visible_in_tree():
  await tap(hud)
  check(g.mode!="trade" and g.money==settled,"even the still-near seller cannot open a closed stall")
  if g.mode!="playing":g.resume()
 var back:bool=await wait_spot(p,"fair → shop",store)
 check(back and live_vendor(p.id)==original,"same vendor physically re-enters shop")
 s.time=City.DAY+City.CLOSE-City.OPEN
 var last_home:bool=await wait_spot(p,"shop → home after fair",home)
 check(last_home and g.money==settled and shop_people(portal,p.id)==0,"ordinary evening home return; no repeat debit")
 print("FAIR ID ",p.id," clone frames ",clones," max native per-frame step ",max_step," tracked ",actor_steps," missing ",missing)
 check(clones==0 and max_step<4.5 and actor_steps>500 and missing==0,"one real NPC, physically continuous, no position jump")
 print("FAIR ACCEPTANCE ",passed,"/",passed+failed)
 physics_frame.disconnect(track)
 g.queue_free();await process_frame
 quit(1 if failed else 0)
