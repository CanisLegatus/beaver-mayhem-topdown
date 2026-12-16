extends "res://tests/district_market_shift.gd"
const Save=preload("res://scripts/investigation/save_store.gd")

func _run()->void:
 if OS.get_environment("XDG_DATA_HOME").is_empty() or [Save.PATH,Save.DISTRICT_STREETS_PATH,Save.DISTRICT_PLAN_PATH,Save.DISTRICT_LARGE_TEST_PATH].any(FileAccess.file_exists):
  printerr("FAIR SAVE needs a fresh isolated XDG_DATA_HOME");quit(1);return
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g)
 await process_frame
 var large:bool="--large-district-test" in OS.get_cmdline_user_args()
 var generation:=10 if large else 9
 var slot:=Save.DISTRICT_LARGE_TEST_PATH if large else Save.DISTRICT_PLAN_PATH
 check(g.level.model.generation==generation and g.world_seed==42,"dormant new-world slot is opened explicitly")
 if g.level.model.generation!=generation:quit(1);return
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var model=g.level.model
 var city=model.civilians
 var plan:Dictionary=model.district_pilot
 var s=g.strategy.state
 var shift:Dictionary=city.market_post
 if not check(not shift.is_empty(),"stable shop and planned fair found on ordinary startup"):quit(1);return
 var vendor:Dictionary=city.staff_at(shift.id)
 var id:String=vendor.id
 await fixture(plan.plaza.approach)
 await frames(75)
 var original:=live_vendor(id)
 if not check(is_instance_valid(original),"actual standalone existing vendor before commute"):quit(1);return
 s.time=float(shift.depart)-City.OPEN-.5
 check(await walking(plan.market_stall_walk),"actual player enters street stall on foot")
 check(await wait_spot(vendor,"shop → fair before saved purchase",shift.point) and live_vendor(id)==original,"seller traveled to booth, not teleported there")
 s.time=125.0 # 13:10; skip calendar wait, never set actor position or readiness
 await frames(36)
 g.money=100
 var hud:Button=g.view.hud.interact
 await frames(4)
 if not check(g.nearby_npc()==original and hud.is_visible_in_tree(),"fair action identifies same seller before save"):quit(1);return
 await tap(hud)
 if not check(g.mode=="trade" and g.trade_from_building.is_empty(),"street commerce before save"):quit(1);return
 var cost:=Trade.price(g,"damage")
 var on_sale:=buy_btn(g.view.panel,"$%d "%cost)
 if not check(is_instance_valid(on_sale),"real purchase button pre-save"):quit(1);return
 await tap(on_sale)
 g.resume();await frames(8)
 var paid:=100-cost
 var before_point:Vector2=original.position
 var before_player:Vector2=g.player.position
 var before_time:float=s.time
 check(g.money==paid and g.inventory.quantity("damage")==1,"one native purchase to persist")
 g.save_game()
 var file:=FileAccess.open(slot,FileAccess.READ)
 if not check(file!=null,"ordinary Save wrote the V4 plan-slot file"):quit(1);return
 var stored:Dictionary=file.get_var(false);file.close()
 var staff:Dictionary=stored.case.people.get(id,{})
 check(stored.version==4 and stored.seed==42 and stored.generation==generation and stored.strategy.time>=125. and stored.strategy.time<150.,"V4 keeps map seed and 13:xx clock")
 check(not staff.is_empty() and staff.workplace==shift.id and staff.position.distance_to(before_point)<1.5,"case payload stores this seller ID, assigned shop and stall coordinates")
 check(stored.money==paid and stored.damage==1,"durable funds and single upgrade")
 g.money=3
 g.damage_level=3
 g.load_game()
 check(g.mode=="notice" or g.mode=="playing","normal Load returned to the world or feedback notice")
 if g.mode=="notice":g.resume()
 city=g.level.model.civilians;s=g.strategy.state
 var now:Dictionary=city.staff_at(shift.id)
 check(now.get("id","")==id and city.market_post==shift,"same seeded post and persistent vendor ID")
 check(absf(s.time-before_time)<1.0 and g.player.position.distance_to(before_player)<1.5,"same real 13:xx clock and player location")
 check(g.money==paid and g.inventory.quantity("damage")==1 and g.trade_from_building.is_empty(),"load did not replay the payment or re-open the trade")
 var restored:Node2D=null
 for i in 100:
  restored=live_vendor(id)
  if is_instance_valid(restored):break
  await physics_frame
 if not check(is_instance_valid(restored),"original ID physically rematerializes at the stall while the world loads"):quit(1);return
 check(restored!=original and restored.position.distance_to(before_point)<3.0,"first visible frame remains at the saved position, no new instance at the shop")
 check(city.fair_status(s).ready and not city.available(now,s),"outdoor services only after resume, not duplicated in shop")
 tracked_vendor=now;physics_frame.connect(track)
 await frames(14)
 check(g.nearby_npc()==restored and hud.is_visible_in_tree(),"loaded seller supplies same real HUD action")
 await tap(hud)
 check(g.mode=="trade" and g.merchant==restored and g.money==paid and g.inventory.quantity("damage")==1,"native reopen is inspection, not an extra checkout")
 g.resume();await frames(6)
 check(g.mode=="playing" and g.money==paid and g.inventory.quantity("damage")==1,"exit leaves restored checkout unchanged")
 s.time=float(shift.end)-City.OPEN
 var store:Vector2=city.work_point(now)
 check(await wait_spot(now,"restored fair → shop",store) and live_vendor(id)==restored,"same reloaded actor walks back to shop")
 s.time=City.CLOSE-City.OPEN
 var home:Vector2=city.home_point(now)
 check(await wait_spot(now,"restored shop → home",home) and live_vendor(id)==restored,"same reloaded actor continues home at ordinary closing time")
 check(clones==0 and missing==0 and max_step<4.5 and g.money==paid and g.inventory.quantity("damage")==1,"no clone, jump, or replayed checkout after restore")
 print("FAIR V4 seller ",id," @ ",City.clock_text(float(stored.strategy.time))," saved ",before_point," loaded ",staff.position,
  " wallet $",g.money," upgrade ",g.inventory.quantity("damage"),", physical frames ",actor_steps,", max step ",max_step,", clones ",clones)
 print("FAIR V4 ACCEPTANCE ",passed,"/",passed+failed)
 physics_frame.disconnect(track)
 g.queue_free();await process_frame
 quit(1 if failed else 0)
