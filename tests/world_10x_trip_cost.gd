extends RefCounted
const D=preload("res://scripts/transit/bus_service.gd")
const Balance=preload("res://scripts/balance.gd")
# Unobstructed 120-unit start/end approaches; street distance is walking lower bound.
const WALK_LEG:=120.0
const STAND_SECONDS:=0.55
static func costs(game)->Array:
 var network=game.transit_network
 for line:Dictionary in network.lines:
  if line.mode!="bus" or line.stop_ids.size()<6:continue
  var ids:Array=line.stop_ids
  var result:Array=[]
  for to_index in [1,3,5]:
   var start:Dictionary=network.stop(ids[0])
   var finish:Dictionary=network.stop(ids[to_index])
   var off:Vector2=(finish.position-start.position).normalized().orthogonal()*WALK_LEG
   var walk:float=(Vector2(finish.position)-off).distance_to(Vector2(start.position)+off)/Balance.PLAYER_SPEED
   for departure in [0.0,12.0,31.0,49.0]:
    var fastest:=INF
    var best_wait:=INF
    var feet:float=WALK_LEG/Balance.PLAYER_SPEED
    for run:Dictionary in game.surface_bus.by_stop.get(start.id,[]):
     if run.label!=line.name:continue
     var ready:float=departure+feet
     for i in run.phases.size():
      var a:Dictionary=run.phases[i]
      if a.stop.id!=start.id:continue
      var phase_clock:float=a.start-run.spread
      var cycle:=floorf((ready-phase_clock)/run.total)
      var visit:float=phase_clock+cycle*run.total
      if ready>=visit+D.DWELL-STAND_SECONDS:visit+=run.total
      var board:=maxf(ready,visit+STAND_SECONDS)
      for j in range(1,run.phases.size()):
       var ix:int=(i+j)%run.phases.size()
       var b:Dictionary=run.phases[ix]
       if b.stop.id!=finish.id:continue
       var arrive:float=visit+b.start-a.start+(run.total if ix<i else 0.)+STAND_SECONDS+feet
       if arrive-departure<fastest:
        fastest=arrive-departure;best_wait=board-ready
       break
    if is_finite(fastest):
     result.append({"stops":to_index,"phase_s":departure,"walk_lower_bound_s":snappedf(walk,.1),"bus_with_wait_s":snappedf(fastest,.1),"wait_s":snappedf(best_wait,.1)})
  return result
 return []
