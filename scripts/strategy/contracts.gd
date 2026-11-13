extends RefCounted
# Every offer refers to a real operation, job, delivery, person or infrastructure object.
var accepted={}
var contributions={}
func offers(s)->Array:
 var result=[]
 for o in s.operations.values():
  if o.status not in ["Preparing","Traveling","Assaulting"]:continue
  var t=s.territories[o.target]
  if not s.hostile("player",t.owner):result.append({"id":"defend-"+o.id,"kind":"defend","operation":o.id,"territory":o.target,"faction":t.owner,"reward":110})
  if not s.hostile("player",o.faction):result.append({"id":"recover-"+o.id,"kind":"recover","operation":o.id,"territory":o.target,"faction":o.faction,"reward":120})
 for t in s.territories.values():
  if t.id=="frontier":continue
  if s.hostile("player",t.owner):
   var client="beaver" if t.owner!="beaver" else "redneck"
   result.append({"id":"sabotage-"+t.id+"-"+str(int(s.time/900)),"kind":"sabotage","territory":t.id,"faction":client,"reward":85})
  else:
   if t.buildings.has("fort") and t.buildings.fort.hp<80:result.append({"id":"repair-"+t.id+"-"+str(t.history.size()),"kind":"repair","territory":t.id,"faction":t.owner,"reward":30})
   if not t.queue.is_empty():result.append({"id":"build-"+t.id+"-"+t.queue[0].kind+"-"+str(t.history.size()),"kind":"build","territory":t.id,"faction":t.owner,"building":t.queue[0].kind,"reward":80})
 for d in s.deliveries.values():
  if d.status=="Traveling" and not s.hostile("player",d.faction):result.append({"id":"escort-"+d.id,"kind":"supply","delivery":d.id,"territory":d.destination,"faction":d.faction,"reward":90})
 var model=s.living.model()
 if model!=null:
  for id in s.living.displaced:
   var p=model.investigation.people[id]
   if p.alive and p.get("missing",false):result.append({"id":"find-"+id,"kind":"witness","person":id,"territory":p.refuge_zone,"faction":s.territories[p.refuge_zone].owner,"reward":65})
 return result.filter(func(m):return not s.rewards.has("contract-"+m.id) and not accepted.has(m.id) and not s.hostile("player",m.faction))
func accept(offer):accepted[offer.id]=offer.duplicate(true)
func contribute(id):contributions[id]=true
func claim(s,id)->int:
 if not accepted.has(id) or s.rewards.has("contract-"+id):return 0
 var m=accepted[id];var t=s.territories.get(m.territory,{})
 if t.is_empty():return 0
 var success=false
 if m.kind in ["defend","recover"]:
  var o=s.operations.get(m.operation,{})
  success=not o.is_empty() and o.status==("Failed" if m.kind=="defend" else "Completed") and t.owner==m.faction and contributions.has(m.operation)
 elif m.kind=="repair":success=t.owner==m.faction and t.buildings.get("fort",{}).get("hp",0)>=100 and contributions.has(id)
 elif m.kind=="build":success=t.owner==m.faction and s.rewards.has("construction-"+t.id+"-"+m.building) and contributions.has(id)
 elif m.kind=="sabotage":success=t.sabotaged_until>s.time and contributions.has("sabotage-"+t.id)
 elif m.kind=="supply":
  var d=s.deliveries.get(m.delivery,{})
  success=not d.is_empty() and d.status=="Completed" and d.assisted>=maxf(200,d.distance*.35)
 elif m.kind=="witness":success=contributions.has(id)
 if not success or s.factions[m.faction].cash<m.reward:return 0
 s.factions[m.faction].cash-=m.reward;s.reward(m.faction,"contract-"+id,10);s.event("Contract completed: "+m.kind+" at "+s.place(t.id));return m.reward
