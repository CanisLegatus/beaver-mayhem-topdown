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
 battles[o.id]={"id":o.id,"zone":o.target,"sides":sides,"status":"Active","next_wave":s.time,"active":{}}
 for r in o.soldiers:sides[o.faction].enrolled[r.id]=true
 for r in o.defenders:
  var f=r.get("faction",defender)
  if f!=defender:sides[defender].tickets-=1
  if not sides.has(f):sides[f]={"tickets":0,"enrolled":{},"dead":{}}
  if f!=defender:sides[f].tickets+=1
  sides[f].enrolled[r.id]=true
func join(id,units,f):
 if not battles.has(id):return
 if not battles[id].sides.has(f):battles[id].sides[f]={"tickets":0,"enrolled":{},"dead":{}}
 var side=battles[id].sides[f]
 for r in units:
  if not side.enrolled.has(r.id):side.enrolled[r.id]=true;side.tickets+=1
func loss(id,soldier,f):
 if not battles.has(id) or not battles[id].sides.has(f):return
 var side=battles[id].sides[f]
 if not side.enrolled.has(soldier) or side.dead.has(soldier):return
 side.dead[soldier]=true;side.tickets=maxi(0,side.tickets-1);battles[id].active.erase(soldier)
func slots(rosters,zones=[]):
 var s=state.get_ref();var allowed={};var total=0
 for b in battles.values():
  if b.status!="Active" or (not zones.is_empty() and b.zone not in zones):continue
  var per_side={};var active={};var count=0
  # Retain currently living active IDs; replacements enter on a bounded wave.
  for roster in rosters:
   if roster.operation!=b.id:continue
   for r in roster.records:
    if b.active.has(r.id) and not r.get("aboard",false) and total<B.GLOBAL_BATTLE_CAP and count<B.BATTLE_CAP and per_side.get(roster.faction,0)<B.SIDE_CAP:
     active[r.id]=true;per_side[roster.faction]=per_side.get(roster.faction,0)+1;count+=1;total+=1;allowed[r.id]=true
  if s.time>=b.next_wave:
   b.next_wave=s.time+B.WAVE_INTERVAL
   for roster in rosters:
    if roster.operation!=b.id or not b.sides.has(roster.faction) or b.sides[roster.faction].tickets<=0:continue
    for r in roster.records:
     if active.has(r.id) or r.get("aboard",false) or total>=B.GLOBAL_BATTLE_CAP or count>=B.BATTLE_CAP or per_side.get(roster.faction,0)>=B.SIDE_CAP:continue
     active[r.id]=true;allowed[r.id]=true;per_side[roster.faction]=per_side.get(roster.faction,0)+1;count+=1;total+=1
  b.active=active
 return allowed
func summary(zone)->String:
 var text=""
 for b in battles.values():
  if b.zone!=zone or b.status!="Active":continue
  for f in b.sides:text+="%s: %d tickets · "%[f,b.sides[f].tickets]
  text+="%d active\n"%b.active.size()
 var s=state.get_ref()
 for o in s.operations.values():
  if o.target==zone and o.get("purpose","")=="reinforce" and o.status=="Traveling":text+="Incoming %d from %s\n"%[o.soldiers.size(),s.place(o.source)]
 return text
