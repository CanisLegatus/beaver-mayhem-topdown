extends RefCounted
## Save and worker boundaries contain only values, never Godot Objects/RIDs.
const MAX_NODES:=200000
const MAX_DEPTH:=48
const MAX_STRING:=65536
static func _check(v:Variant,depth:int,budget:Array[int])->bool:
 budget[0]-=1
 if depth>MAX_DEPTH or budget[0]<0:return false
 match typeof(v):
  TYPE_NIL,TYPE_BOOL,TYPE_INT:return true
  TYPE_FLOAT:return is_finite(v)
  TYPE_STRING,TYPE_STRING_NAME:return str(v).length()<=MAX_STRING
  TYPE_ARRAY:
   if v.size()>MAX_NODES:return false
   for item in v:
    if not _check(item,depth+1,budget):return false
   return true
  TYPE_DICTIONARY:
   if v.size()>MAX_NODES:return false
   for key in v:
    if not (key is String or key is StringName or key is int) or not _check(key,depth+1,budget) or not _check(v[key],depth+1,budget):return false
   return true
 return false
static func valid(v:Variant)->bool:
 var budget:Array[int]=[MAX_NODES]
 return _check(v,0,budget)
