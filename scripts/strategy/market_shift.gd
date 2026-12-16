extends RefCounted
## One scheduled outdoor shift for an existing shopkeeper.
## Clocks use the shared 720-second city day. No new records, actor, tick or save fields.
const START:=380.0 # 12:40
const END:=490.0 # 16:20
const COUNTER_SPEED:=42.0 # minimum undisturbed native merchant walk speed

static func prepare(model,posts:Dictionary)->Dictionary:
 if model.generation<9 or model.district_pilot.is_empty():return {}
 var plan:Dictionary=model.district_pilot
 var plaza:Dictionary=plan.plaza
 var shop:Dictionary=plan.shop
 var point:Vector2=plaza.get("workpoint",Vector2.INF)
 var way:PackedVector2Array=plan.get("market_walk",PackedVector2Array())
 if not point.is_finite() or not Rect2(plaza.footprint).has_point(point) or way.size()<2:return {}
 var physical:Dictionary={}
 for lot:Dictionary in model.chunks[shop.cell].buildings:
  if lot.type=="shop" and lot.get("district_stall_workpoint",Vector2.INF)==point and posts.has(lot.id):
   physical=lot;break
 if physical.is_empty():return {}
 var length:=point.distance_to(way[0])+95. # allowance for interior threshold and slowing at bends
 for i in range(1,way.size()):length+=way[i-1].distance_to(way[i])
 var travel:=ceilf(length/COUNTER_SPEED+8.)
 if travel>55.0:return {} # do not advertise a short fair shift if the baked walk isn't one
 return {"id":physical.id,"point":point,"depart":START-maxf(14.,travel),"start":START,"end":END,"back":END+maxf(14.,travel),"route_length":length,"path":way}

static func venue(post:Dictionary,phase:float)->String:
 if post.is_empty() or phase<post.depart or phase>=post.back:return "counter"
 if phase<post.start:return "going"
 return "stall" if phase<post.end else "returning"
