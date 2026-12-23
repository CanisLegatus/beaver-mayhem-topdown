extends RefCounted
## Existing metro is station-local; there is no world train actor to observe.
## This is a bounded presentation of the nearest actual leg's station clocks.
## The station consumes these same objects (including run_id and reversals).
const Plan=preload("res://scripts/transit/metro_services.gd")
const Clock=preload("res://scripts/transit/metro_track_service.gd")
const KEY=&"metro_observed_service"
const MAX_CATCHUP=240.
var network
var plan
var anchor:={}
var leg:={}
var hall_clocks:={}
var timestamp:=0.
var initialized:=false

static func nearest_leg(network_,point:Vector2)->Dictionary:
 var best:=INF
 var result:={}
 for row:Dictionary in network_.lines:
  if row.mode!="metro" or row.get("service_class","")=="express":continue
  var ids:Array=row.stop_ids
  for i in range(ids.size() if row.get("circular",false) else ids.size()-1):
   var a:Dictionary=network_.stop(ids[i]);var b:Dictionary=network_.stop(ids[(i+1)%ids.size()])
   var p:Vector2=a.position;var q:Vector2=b.position
   var near:=Geometry2D.get_closest_point_to_segment(point,p,q)
   var dist:=point.distance_squared_to(near)
   if dist>=best:continue
   best=dist
   var first:=point.distance_squared_to(p)<=point.distance_squared_to(q)
   result={"line":row.id,"row":row,"anchor":a if first else b,"neighbor":b if first else a,
    "side":0 if first else 1,"distance":sqrt(dist),"world_nearest":near}
 return result

static func clocks_for(plan_,stop_id:String,epoch:float,number:int,wait:float,phase:=0.)->Dictionary:
 var result:={}
 for i in plan_.halls.size():
  var row:Dictionary=plan_.halls[i]
  var pair:=[Clock.new(),Clock.new()]
  for side in 2:
   var incoming:Array[Dictionary]=plan_.options(row,stop_id,1 if side==0 else -1)
   var slot:=epoch+phase+float(i*7+side*13)
   if incoming.size()==2:pair[side].setup_mix(incoming,slot)
   else:pair[side].setup(incoming,number,fposmod(wait+float(i*7+side*13),38.)+.4)
  result[row.id]=pair
 return result

static func step_pair(pair:Array,side:int,dt:float,hold:=false)->String:
 var clock=pair[side]
 var opposite=pair[1-side]
 var cue:String=clock.step(dt,hold,not opposite.pocket.is_empty())
 if cue=="departure" and clock.current.get("alight_only",false):opposite.reserve_return(clock.current)
 return cue

static func obtain(game):
 var choice:=nearest_leg(game.transit_network,game.level.home_site.door)
 if choice.is_empty() or game.level.model.generation<10:return null
 var old=game.get_meta(KEY,null) if game.has_meta(KEY) else null
 if old!=null and old.valid_for(game,choice.anchor.id):old.sync(game.strategy.state.time);return old
 var projection=load("res://scripts/transit/metro_observation.gd").new()
 projection.network=game.transit_network;projection.leg=choice;projection.anchor=choice.anchor
 projection.plan=Plan.new();projection.plan.snapshot(game);projection.plan.platforms(choice.anchor.id,"")
 if projection.plan.halls.is_empty():return null
 projection.timestamp=game.strategy.state.time
 projection.hall_clocks=clocks_for(projection.plan,choice.anchor.id,projection.timestamp,floori(projection.timestamp/48.),fposmod(28.-projection.timestamp,48.))
 projection.initialized=true;game.set_meta(KEY,projection)
 return projection

func valid_for(game,stop_id:String)->bool:
 if not initialized or network!=game.transit_network or stop_id!=anchor.id:return false
 var now:float=game.strategy.state.time
 if now<timestamp-1. or now-timestamp>MAX_CATCHUP:return false
 # An owner change invalidates a timetable snapshot just as opening a new station does.
 for stop:Dictionary in network.stops:
  if stop.mode!="metro":continue
  var territory:Dictionary=game.strategy.state.territories.get(stop.get("province",stop.zone),{})
  if plan.owners.get(stop.id)!=str(territory.get("owner",stop.get("faction","neutral"))):return false
 return true

func sync(now:float)->void:
 var remaining:=maxf(0.,now-timestamp)
 if remaining>MAX_CATCHUP:return
 # Exact same station clock transitions, fixed 60Hz, bounded to one station.
 # Timestamp is advanced fractionally only when a full step fits.
 var steps:=floori(remaining*60.+.00001)
 for i in steps:
  for pair:Array in hall_clocks.values():
   for side in 2:step_pair(pair,side,1./60.)
 timestamp+=float(steps)/60.

func sample(line_id:String,side_toward:int,offset:float)->Dictionary:
 var pair:Array=hall_clocks.get(line_id,[])
 if pair.is_empty():return {}
 var result:={}
 var nearest:=INF
 for side in 2:
  var c=pair[side]
  # Observe the real departure to the adjacent stop, or the real incoming
  # train from it on the opposite track. Never manufacture a periodic pass.
  if not c.visible() or c.current.is_empty():continue
  if side==side_toward and c.stage!=3:continue
  if side!=side_toward and c.stage!=0:continue
  var along:=absf(c.offset())
  var distance:=absf(along-offset)
  if distance>31. or distance>=nearest:continue
  nearest=distance
  result={"station":anchor.id,"line":line_id,"side":side,"run_id":c.current.run_id,"operator":c.current.operator_id,
   "terminal":c.current.terminal,"clock_stage":c.stage,"offset":c.offset(),"projected_z":along-offset,"timestamp":timestamp}
 return result

func take_station(game,stop_id:String)->Dictionary:
 if not valid_for(game,stop_id):return {}
 sync(maxf(timestamp,game.strategy.state.time))
 game.remove_meta(KEY)
 initialized=false
 return hall_clocks
