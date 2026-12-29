extends RefCounted
## Same bounded value-only contract as the existing card guard, with no
## recursive call for every scalar tape cell or signal. Container nodes
## alone enter the explicit work stack. Cycles cannot exceed depth/budget.
const MAX_NODES:=200000
const MAX_DEPTH:=48
const MAX_STRING:=65536
static func valid(v:Variant)->bool:
 var values:Array=[v];var depths:Array[int]=[0];var remaining:=MAX_NODES
 while not values.is_empty():
  var item:Variant=values.pop_back()
  var depth:int=depths.pop_back()
  remaining-=1
  if remaining<0 or depth>MAX_DEPTH:return false
  match typeof(item):
   TYPE_NIL,TYPE_BOOL,TYPE_INT:pass
   TYPE_FLOAT:
    if not is_finite(item):return false
   TYPE_STRING:
    if item.length()>MAX_STRING:return false
   TYPE_STRING_NAME:
    if str(item).length()>MAX_STRING:return false
   TYPE_ARRAY:
    if item.size()>remaining or (depth>=MAX_DEPTH and not item.is_empty()):return false
    for value in item:
     match typeof(value):
      TYPE_NIL,TYPE_BOOL,TYPE_INT:remaining-=1
      TYPE_FLOAT:
       remaining-=1
       if not is_finite(value):return false
      TYPE_STRING:
       remaining-=1
       if value.length()>MAX_STRING:return false
      TYPE_STRING_NAME:
       remaining-=1
       if str(value).length()>MAX_STRING:return false
      TYPE_ARRAY,TYPE_DICTIONARY:
       values.append(value);depths.append(depth+1)
      _:return false
     if remaining<0:return false
   TYPE_DICTIONARY:
    if item.size()*2>remaining or (depth>=MAX_DEPTH and not item.is_empty()):return false
    for key in item:
     remaining-=1
     match typeof(key):
      TYPE_INT:pass
      TYPE_STRING:
       if key.length()>MAX_STRING:return false
      TYPE_STRING_NAME:
       if str(key).length()>MAX_STRING:return false
      _:return false
     var value:Variant=item[key]
     match typeof(value):
      TYPE_NIL,TYPE_BOOL,TYPE_INT:remaining-=1
      TYPE_FLOAT:
       remaining-=1
       if not is_finite(value):return false
      TYPE_STRING:
       remaining-=1
       if value.length()>MAX_STRING:return false
      TYPE_STRING_NAME:
       remaining-=1
       if str(value).length()>MAX_STRING:return false
      TYPE_ARRAY,TYPE_DICTIONARY:
       values.append(value);depths.append(depth+1)
      _:return false
     if remaining<0:return false
   _:return false
 return true
