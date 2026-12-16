extends RefCounted
## Immutable operating boundaries for one continuous underground journey.
## Taking the snapshot once also avoids scanning politics at render frequency.
const NAMES := {"redneck":"Лесорубы","beaver":"Бобры","spacex":"SpaceX","outcast":"Изгои","neutral":"Свободная линия"}
var owners:Dictionary={}
var network
var enabled:=false
var halls:Array[Dictionary]=[]
var hall:=0
var endpoints:Dictionary={}

func snapshot(game)->void:
 network=game.transit_network
 enabled=game.level.model.generation>=10
 if not enabled:return
 for stop:Dictionary in network.stops:
  if stop.mode!="metro":continue
  var territory:Dictionary=game.strategy.state.territories.get(stop.get("province",stop.zone),{})
  owners[stop.id]=str(territory.get("owner",stop.get("faction","neutral")))

func platforms(stop_id:String,preferred:String)->void:
 halls.clear()
 hall=0
 for row:Dictionary in network.lines:
  if row.mode!="metro" or row.get("service_class","")=="express" or stop_id not in row.stop_ids:continue
  if row.id==preferred:hall=halls.size()
  halls.append(row)

func hall_id()->String:
 return "" if halls.is_empty() else str(halls[hall].id)

func adjacent(side:int)->String:
 var index:=hall+side
 return str(halls[index].name).trim_prefix("Метро ") if index>=0 and index<halls.size() else ""

static func neighbour(row:Dictionary,station:String,dir:int)->String:
 var ids:Array=row.stop_ids
 var index:=ids.find(station)
 if index<0 or ids.size()<2:return ""
 var target:=index+dir
 if row.get("circular",false):target=posmod(target,ids.size())
 return str(ids[target]) if target>=0 and target<ids.size() else ""

func endpoint(row:Dictionary,station:String,dir:int,operator_id:String)->Dictionary:
 # A returning foreign consist retains its identity. Only the next arrival,
 # not its point of departure, determines whether it has reached a limit.
 var key:="%s/%s/%d/%s"%[row.id,station,dir,operator_id]
 if endpoints.has(key):return endpoints[key]
 var at:=station
 var reason:="loop"
 for i in row.stop_ids.size():
  var following:=neighbour(row,at,dir)
  if following.is_empty():
   reason="end";break
  at=following
  if owners[at]!=operator_id:
   reason="frontier";break
 var label:="По кольцу" if reason=="loop" else str(network.stop(at).name)
 var result:={"terminal_id":at,"terminal":label,"reason":reason}
 endpoints[key]=result
 return result

func offer(row:Dictionary,station:String,dir:int,operator_id:String,alight:=false)->Dictionary:
 var end:=endpoint(row,station,dir,operator_id)
 return {"row":row,"dir":dir,"line":str(row.id),"operator_id":operator_id,
  "terminal":end.terminal,"terminal_id":end.terminal_id,"terminal_reason":end.reason,"alight_only":alight}

func options(row:Dictionary,station:String,dir:int)->Array[Dictionary]:
 var output:Array[Dictionary]=[]
 var origin:=neighbour(row,station,-dir)
 if not neighbour(row,station,dir).is_empty():output.append(offer(row,station,dir,owners[station]))
 # On a frontier the incoming foreign train unloads first and clears the
 # platform. Nobody may board it as the onward local train.
 if not origin.is_empty() and owners[origin]!=owners[station]:
  output.append(offer(row,station,-dir,owners[origin],true))
 return output

static func operator_name(id:String)->String:return NAMES.get(id,"Свободная линия")
