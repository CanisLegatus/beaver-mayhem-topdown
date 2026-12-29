extends RefCounted
## Provider source is loaded only when selected. The static index is just an
## ID routing table, not a second implementation of any game's rules.
const PATHS:={
 "klondike":"classic","freecell":"classic","spider":"classic","yukon":"classic",
 "pyramid":"extra","tripeaks":"extra","scorpion":"extra","forty_thieves":"extra","canfield":"extra","golf":"extra",
 "whist":"bridge","bridge":"bridge","preferans":"preferans",
 "holdem":"poker_durak","five_card_draw":"poker_durak","durak":"poker_durak","transfer_durak":"poker_durak"}
const PROVIDERS:=["classic","extra","bridge","preferans","poker_durak"]
const REQUIRED:=["games","new_game","legal_actions","apply_action","view","validate"]
static func path_for(id:String)->String:
 return "res://scripts/cards/%s/provider.gd"%PATHS[id] if PATHS.has(id) else ""
static func provider_for(id:String)->Script:
 var path:=path_for(id)
 if path.is_empty() or not ResourceLoader.exists(path):return null
 var provider:=load(path) as Script
 if provider==null or not provider.can_instantiate():return null
 for method:String in REQUIRED:
  if not provider.has_method(method):return null
 return provider
static func descriptors()->Array:
 var out:Array=[]
 var seen:Dictionary={}
 for group:String in PROVIDERS:
  var path:="res://scripts/cards/%s/provider.gd"%group
  if not ResourceLoader.exists(path):continue
  var p:=load(path) as Script
  if p==null or not p.has_method("games"):continue
  for row in p.call("games"):
   if not row is Dictionary or not row.get("id") is String or PATHS.get(row.id)!=group or seen.has(row.id):continue
   seen[row.id]=true;out.append(row.duplicate(true))
 return out
static func descriptor(id:String,p:Script)->Dictionary:
 if p==null:return {}
 for row in p.call("games"):
  if row is Dictionary and row.get("id")==id:return row.duplicate(true)
 return {}
