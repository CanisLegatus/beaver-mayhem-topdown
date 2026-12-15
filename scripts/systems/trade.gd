extends RefCounted
const Catalog=preload("res://scripts/systems/inventory.gd")
static func price(game,item:String)->int:
 if not Catalog.ITEMS.has(item):return 0
 var cost=Catalog.ITEMS[item].price*(1+game.inventory.quantity(item) if item in ["armor","damage","rate"] else 1)
 if is_instance_valid(game.strategy) and is_instance_valid(game.merchant):
  var f=game.strategy.state.territories[game.strategy.state.key(Vector2i(game.merchant.position/800))].owner
  if game.strategy.state.has_agreement(f,"Trade"):cost=maxi(1,int(cost*.85))
 return cost
static func unavailable(game,item:String)->String:
 if not Catalog.ITEMS.has(item):return "Unknown item."
 if not is_instance_valid(game.merchant) or game.merchant.case_id=="":return "The seller is absent."
 var p=game.level.model.investigation.people.get(game.merchant.case_id,{})
 var remote_visit:bool=not game.trade_from_building.is_empty() and p.get("workplace","")==game.trade_from_building
 if not game.merchant.visible or game.merchant.is_queued_for_deletion() or (not remote_visit and game.player.position.distance_to(game.merchant.position)>125):return "The seller is not available here."
 if p.get("workplace","")!="" and game.merchant.position.distance_to(game.level.model.civilians.work_point(p))>45:return "The seller is away from the service post."
 if not game.level.model.civilians.available(p,game.strategy.state):return "Seller is "+p.get("task","absent").to_lower()+". Return during working hours."
 if p.get("service","")!=Catalog.ITEMS[item].shop:return "This item is sold at the "+Catalog.ITEMS[item].shop+"."
 if game.inventory.quantity(item)>=Catalog.ITEMS[item].limit:return "Maximum stock / upgrade level reached."
 if game.money<price(game,item):return "Collect more coins first."
 return ""
static func buy(game,item:String)->String:
 if game.mode!="trade":return "Shop is closed."
 var reason=unavailable(game,item)
 if reason!="":return reason
 game.money-=price(game,item)
 match item:
  "armor":game.inventory.armor+=1;game.player.max_hp+=Catalog.ARMOR_HP;game.player.hp=mini(game.player.hp+Catalog.ARMOR_HP,game.player.max_hp)
  "damage":game.damage_level+=1
  "rate":game.rate_level+=1
  _:game.inventory.counts[item]+=1
 game.update_hud();return "Purchased "+Catalog.ITEMS[item].name+"."
