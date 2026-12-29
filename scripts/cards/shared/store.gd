extends RefCounted
const Stats=preload("res://scripts/cards/shared/stats.gd")
const Values=preload("res://scripts/cards/shared/value_guard.gd")
const Session=preload("res://scripts/cards/shared/session.gd")
static func fresh()->Dictionary:return {"version":1,"slots":{},"statistics":Stats.fresh(),"reading":{}}
static func restore(raw:Variant)->Dictionary:
 if not raw is Dictionary or raw.get("version")!=1 or not Values.valid(raw) or var_to_bytes(raw).size()>4*1024*1024:return fresh()
 if not raw.get("slots") is Dictionary or not raw.get("reading") is Dictionary or not raw.get("statistics") is Dictionary:return fresh()
 var out:=fresh()
 out.statistics=Stats.normalize(raw.statistics).duplicate(true);out.reading=raw.reading.duplicate(true)
 for key in raw.slots:
  if not key is String or key.length()>80 or not raw.slots[key] is Dictionary:continue
  var record:Dictionary=raw.slots[key]
  if not record.get("escrow",0) is int or int(record.get("escrow",0))<0 or int(record.get("escrow",0))>100000 or not record.get("settled",false) is bool:continue
  # Do not silently drop active escrow if provider is not available during
  # early import. Keep bounded data; host validates on actual open.
  if not record.get("session") is Dictionary:continue
  out.slots[key]=record.duplicate(true)
 return out
