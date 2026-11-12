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
 if game.pursuit.vehicles.size()>=2:return
 var target=data_position(id)
 var road=game.pursuit.road
 var goal=road.nearest(target)
 var path=PackedVector2Array()
 for node in road.graph.get_point_ids():
  var start=road.graph.get_point_position(node)
  if start.distance_to(target)<950 or start.distance_to(target)>2200 or game.level.spawn_in_view(start,game.player.position):continue
  var candidate=road.graph.get_point_path(node,goal)
  if candidate.size()>1 and game.pursuit.path_available(candidate):path=candidate;break
 if path.is_empty():return
 if game.level.enemy_count()+game.pursuit.reserved_seats()+3>game.level.max_enemies:return
 var ids=[]
 for i in range(3):
  var actor=game.create_enemy("engineer" if i==0 else "lumberjack",path[0]);game.pursuit.register(actor,event.group)
  ids.append(actor.pursuit_id);game.pursuit.virtualize(actor)
 var group=game.pursuit.groups[event.group];group.alerted=true;group.last_seen=game.player.position;group.contact=game.elapsed;group.transport_target=target;group.rides_left=0
 var car=preload("res://scripts/combat/pursuit_vehicle.gd").new();car.setup(game.pursuit,event.group,ids,path);game.world.add_child(car);game.pursuit.vehicles.append(car)
 for member_id in ids:game.pursuit.members[member_id].vehicle=car
 game.sound.play_sfx("engine");event.phase="active"
func data_position(id):return game.level.model.investigation.people[id].position
