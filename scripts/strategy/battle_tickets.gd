extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
var battles={}
var state
func setup(s):state=weakref(s)
func begin(o):
 if battles.has(o.id):return
 var s=state.get_ref();var sides={}
 sides[o.faction]={"tickets":o.soldiers.size(),"enrolled":{},"dead":{}}
 var defender=s.territories[o.target].owner
 sides[defender]={"tickets":o.defenders.size(),"enrolled":{},"dead":{}}
 battles[o.id]={"id":o.id,"zone":o.target,"sides":sides,"status":"Active","active":{}}
 for r in o.soldiers:sides[o.faction].enrolled[r.id]=true
 for r in o.defenders:
  var f=r.get("faction",defender)
  if f!=defender:sides[defender].tickets-=1
  if not sides.has(f):sides[f]={"tickets":0,"enrolled":{},"dead":{}}
  if f!=defender:sides[f].tickets+=1
  sides[f].enrolled[r.id]=true
func end(id):
 if not battles.has(id):return
 battles[id].status="Ended";battles[id].active.clear()

func withdraw(id,record,f):
 var side=battles.get(id,{}).get("sides",{}).get(f,{})
 if side.is_empty() or not side.enrolled.has(record) or side.dead.has(record):return
 side.enrolled.erase(record);side.tickets-=1;battles[id].active.erase(record)

func join(id,units,f):
 if not battles.has(id) or battles[id].status!="Active":return
 if not battles[id].sides.has(f):battles[id].sides[f]={"tickets":0,"enrolled":{},"dead":{}}
 var side=battles[id].sides[f]
 for r in units:
  if not side.enrolled.has(r.id):side.enrolled[r.id]=true;side.tickets+=1
func loss(id,soldier,f):
 if not battles.has(id) or not battles[id].sides.has(f):return
 var side=battles[id].sides[f]
 if not side.enrolled.has(soldier):battles[id].active.erase(soldier);return
 if side.dead.has(soldier):return
 side.dead[soldier]=true;side.tickets=maxi(0,side.tickets-1);battles[id].active.erase(soldier)
func slots(rosters,zones=[],physical_only=false):
 var allowed={}
 var by_battle={}
 for roster in rosters:
  if not by_battle.has(roster.operation):by_battle[roster.operation]=[]
  by_battle[roster.operation].append(roster)
 for b in battles.values():
  b.active.clear()
  if b.status!="Active" or (not zones.is_empty() and b.zone not in zones):continue
  for roster in by_battle.get(b.id,[]):
   var enrolled=b.sides.get(roster.faction,{}).get("enrolled",{})
   var dead=b.sides.get(roster.faction,{}).get("dead",{})
   for r in roster.records:
    if r.get("aboard",false) or dead.has(r.id) or (physical_only and not r.get("physical",false)):continue
    if not enrolled.has(r.id) and not r.get("raid_arrived",false):continue
    b.active[r.id]=true
    allowed[r.id]=true
 return allowed
func summary(zone)->String:
 var text=""
 for b in battles.values():
  if b.zone!=zone or b.status!="Active":continue
  for f in b.sides:
   var side=b.sides[f];var active=0
   for id in side.get("enrolled",{}):
    if b.active.has(id):active+=1
   text+="%s · участников %d · тикетов %d · в волне %d\n"%[f,side.get("enrolled",{}).size()-side.get("dead",{}).size(),side.tickets,active]
 var s=state.get_ref()
 for o in s.operations.values():
  if o.target==zone and o.get("purpose","")=="reinforce" and o.status=="Traveling":text+="Подкрепление %d из %s\n"%[o.soldiers.size(),s.place(o.source)]
 return text
