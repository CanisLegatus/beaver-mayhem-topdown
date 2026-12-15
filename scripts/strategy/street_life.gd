extends RefCounted
# Shared street tours; only cursors/positions live in persistent person/soldier records.
var state_ref
var state:
 get:return state_ref.get_ref() if state_ref!=null else null
 set(value):state_ref=weakref(value)
var tours={}
func setup(s):state=s
func tour(zone)->Array:
 if tours.has(zone):return tours[zone]
 var result=[]
 var t=state.territories[zone]
 for row in range(3):
  for column in range(3):
   var x=column if row%2==0 else 2-column
   var base=t.bounds.position+Vector2(x,row)*800
   # Walk both street arms, including their ends, instead of circling the crossing.
   for p in [Vector2(400,440),Vector2(400,70),Vector2(400,440),Vector2(70,440),Vector2(730,440),Vector2(400,440),Vector2(400,730),Vector2(400,440)]:result.append(base+p)
 for offset in [Vector2(2,1),Vector2(2,0),Vector2(1,0),Vector2(0,0)]:result.append(t.bounds.position+offset*800+Vector2(400,440))
 tours[zone]=result
 return result
func goal(record,zone,pos)->Vector2:
 if zone=="frontier":return pos
 var path=tour(zone)
 if not record.has("street_index"):
  var nearest=0;var distance=INF
  for i in range(path.size()):
   var d=pos.distance_squared_to(path[i])
   if d<distance:distance=d;nearest=i
  record.street_index=nearest
 var index=int(record.street_index)%path.size()
 if pos.distance_to(path[index])<35:index=(index+1)%path.size();record.street_index=index
 return path[index]
func advance(record,zone,dt,speed):
 var pos=record.get("position",state.territories[zone].control)
 if not pos.is_finite():pos=state.territories[zone].control
 var budget=dt*speed
 for step in range(100):
  var point=goal(record,zone,pos);var distance=pos.distance_to(point)
  if distance>budget:pos=pos.move_toward(point,budget);break
  pos=point;budget-=distance
  if budget<=0:break
 record.position=pos
func person_zone(p)->String:
 if not p.has("street_zone"):p.street_zone=state.key(p.cell)
 return p.street_zone
func gunfire(pos,faction):
 var zone=state.key(Vector2i(pos/800))
 var t=state.territories[zone]
 if not state.civic_enabled and zone!="frontier" and faction=="player" and state.hostile(faction,t.owner):
  state.report_attack(zone,pos,faction)
  state.security.assault(zone,pos)
 # Alarm expires after the last local shot; a contested province alone causes no fear.
 t["shot_position"]=pos;t["shot_until"]=state.time+7.0
