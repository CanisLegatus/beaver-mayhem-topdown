extends Node
var game
func setup(g):game=g
func _process(dt):
 if game.mode!="playing" or not is_instance_valid(game.player):return
 var data=game.level.model.investigation
 for id in data.events:
  var event=data.events[id]
  if event.phase=="delay":
   event.remaining-=dt
   if event.remaining<=0:dispatch(id,event)
  elif event.phase=="active":
   var live=false
   if event.has("soldier_ids"):
    var s=game.strategy.state
    for territory in s.territories.values():
     for r in territory.militia:
      if r.id in event.soldier_ids:live=true
    for operation in s.operations.values():
     for r in operation.soldiers+operation.defenders:
      if r.id in event.soldier_ids:live=true
    var operation=s.operations.get(event.get("operation",""),{})
    if not event.get("hostility_started",false) and operation.get("status","") in ["Completed","Assaulting"]:
     event["hostility_started"]=true
     var zone=s.key(Vector2i(data_position(id)/800))
     if s.territories[zone].owner==event.faction:
      var memory=s.security.record(zone);memory.state="Hostile";memory.hostile_until=s.time+180;memory.reason="Witness called armed support"
   else:
    # Existing legacy case events retain their pursuit registry identities.
    var group=game.pursuit.groups.get(event.group,{"ids":[]})
    for member_id in group.ids:
     if not game.pursuit.members[member_id].dead:live=true
   if not live:
    event.phase="defeated";data.people[id].state="BETRAYAL_FAILED"
    data.record("aftermath-"+id,"The reinforcement was defeated. "+data.people[id].name+" may talk now.","Confirmed")
   elif game.player.position.distance_to(data.people[id].position)>1900:
    event.phase="escaped";data.people[id].state="PLAYER_ESCAPED"
    data.record("aftermath-"+id,"You escaped the ambush. The roadside papers and other witnesses remain available.","Confirmed")
func dispatch(id,event):
 # Betrayal is an armed logistics request, not a source of free cars or troops.
 event.remaining=2.0
 var s=game.strategy.state;var zone=s.key(Vector2i(data_position(id)/800))
 if zone=="frontier":return
 var faction=s.territories[zone].owner
 var operation=""
 if faction in ["spacex","redneck"]:
  var donors=s.territories.values().duplicate()
  donors.sort_custom(func(a,b):return a.control.distance_squared_to(data_position(id))<b.control.distance_squared_to(data_position(id)))
  for donor in donors:
   if donor.id!=zone and donor.owner==faction:
    operation=s.reinforce(donor.id,zone,faction,3)
    if operation!="":break
 else:
  for attacker in ["spacex","redneck"]:
   operation=s.order(attacker,zone,3)
   if operation!="":faction=attacker;break
 if operation=="":return # Wait for an actual accessible donor and available vehicle.
 var o=s.operations[operation];o["ambush"]=true
 event["soldier_ids"]=o.soldiers.map(func(r):return r.id)
 event["operation"]=operation;event["faction"]=faction;event.phase="active"
 game.sound.play_sfx("engine")
func data_position(id):return game.level.model.investigation.people[id].position
