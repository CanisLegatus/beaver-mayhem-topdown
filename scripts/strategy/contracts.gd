extends RefCounted
# Offers point to live state, and completion requires a recorded contribution.
var accepted={}
var contributions={}
func offers(s)->Array:
 var result=[]
 for o in s.operations.values():
  if o.status!="Assaulting":continue
  var t=s.territories[o.target]
  if not s.hostile("player",t.owner):result.append({"id":"defend-"+o.id,"kind":"defend","operation":o.id,"territory":o.target,"faction":t.owner,"reward":90})
 for id in s.intel:
  var t=s.territories[id]
  if s.hostile("player",t.owner) or t.owner=="neutral":continue
  if t.buildings.has("fort") and t.buildings.fort.hp<80:result.append({"id":"repair-"+id+"-"+str(t.history.size()),"kind":"repair","territory":id,"faction":t.owner,"reward":25})
 return result
func accept(offer):accepted[offer.id]=offer.duplicate(true)
func contribute(operation):contributions[operation]=true
func claim(s,id)->int:
 if not accepted.has(id) or s.rewards.has("contract-"+id):return 0
 var m=accepted[id];var t=s.territories[m.territory];var success=false
 if m.kind=="defend":
  var o=s.operations.get(m.operation,{})
  success=not o.is_empty() and o.status=="Failed" and t.owner==m.faction and contributions.has(m.operation)
 elif m.kind=="repair":success=t.owner==m.faction and t.buildings.get("fort",{}).get("hp",0)>=100 and contributions.has(id)
 if not success:return 0
 if s.factions[m.faction].cash<m.reward:return 0
 s.factions[m.faction].cash-=m.reward;s.reward(m.faction,"contract-"+id,10);return m.reward
