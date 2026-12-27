extends SceneTree
const Hub=preload("res://scripts/jobs/port_hub/lab.gd")
class Owner:
 extends Node
 var money:=1500
class City:
 extends RefCounted
 var territories:Dictionary={"zone-3-3":{"stock":19.0,"supplied":true}}
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var owner:=Owner.new();root.add_child(owner)
 var city:=City.new();var first:=Hub.new();root.add_child(first)
 if not first.bind_campaign(owner,city,"zone-3-3"):quit(1);return
 first.begin(owner,first);await process_frame
 first._trade_call(first.economy.buy_equipment.bind("pots"),"gear")
 first.economy.hold.crab=13.
 first.berth_pots.append({"id":"pot-7","at":Vector2(45.,80.)})
 first.room_open_states[6]=true
 var actual_wallet:=owner.money
 first.queue_free();await process_frame
 var second:=Hub.new();root.add_child(second)
 if not second.bind_campaign(owner,city,"zone-3-3"):quit(1);return
 second.begin(owner,second);await process_frame
 var ok:bool=actual_wallet==1410 and second.economy.wallet==1410 and actual_wallet==owner.money
 ok=ok and second.economy.gear.pots==1 and second.economy.hold.crab==13. and second.berth_pots.size()==1 and second.door_rows[0].open
 second.economy.inventory.fish=22.;second.economy.ship_cargo("fish",20.);second.economy.tick(36.)
 ok=ok and city.territories["zone-3-3"].stock>21.3
 second.queue_free();owner.queue_free();await process_frame
 print("PORT_CAMPAIGN_REENTRY ",1 if ok else 0,"/1")
 quit(int(not ok))
