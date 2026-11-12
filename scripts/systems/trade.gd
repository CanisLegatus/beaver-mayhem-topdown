extends RefCounted
const Balance=preload("res://scripts/balance.gd")
static func price(game,item:String)->int:
 return Balance.PRICES[item]*(1+(game.damage_level if item=="damage" else game.rate_level if item=="rate" else 0))
static func buy(game,item:String)->String:
 if game.mode!="trade":return "Shop is closed."
 if not Balance.PRICES.has(item):return "Unknown item."
 if item=="heal" and game.player.hp>=game.player.max_hp:return "Already healthy."
 if item=="damage" and game.damage_level>=Balance.MAX_UPGRADES:return "Damage is fully upgraded."
 if item=="rate" and game.rate_level>=Balance.MAX_UPGRADES:return "Rate is fully upgraded."
 var cost=price(game,item)
 if game.money<cost:return "Collect more coins first."
 game.money-=cost
 if item=="heal":game.player.hp=game.player.max_hp
 if item=="damage":game.damage_level+=1
 if item=="rate":game.rate_level+=1
 game.update_hud()
 return "Deal done. The forest thanks you."
