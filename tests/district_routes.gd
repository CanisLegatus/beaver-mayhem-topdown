extends SceneTree

const DATA=preload("res://scripts/world/world_data.gd")
const STATE=preload("res://scripts/strategy/world_state.gd")
const ASSETS=preload("res://scripts/systems/asset_bank.gd")
var errors=0

func _initialize():run.call_deferred()

func check(valid:bool,message:String):
 if valid:print("PASS ",message)
 else:
  errors+=1
  push_error("FAIL "+message)

func run():
 var start=Time.get_ticks_msec()
 var assets=ASSETS.new()
 for i in range(4):
  var sprite=assets.get_texture("tech_campus_%d"%i)
  check(sprite is AtlasTexture and sprite.get_width()>150,"SpaceX prop %d resolves to its own atlas region"%i)
 for seed_value in [7,8,42,195]:
  var model=DATA.new()
  model.generate(seed_value,4)
  var state=STATE.new();state.setup(model)
  var route_count=0;var failed=[]
  var sites={}
  for chunk in model.chunks.values():
   for site in chunk.get("district_sites",[]):sites[site.faction]=sites.get(site.faction,0)+1
  for province in state.territories.values():
   if province.id=="frontier":continue
   for target_id in state.neighbors(province.id):
    var target=state.territories[target_id]
    var route=state.logistics.route(province.base.road_entry,target.base.road_entry,province.owner,target.id)
    if route.size()>1 and target.bounds.has_point(route[-1]):route_count+=1
    else:failed.append(province.id+" → "+target_id)
  print("SEED ",seed_value," connected=",route_count," failures=",failed," sites=",sites)
  check(route_count==168 and failed.is_empty(),"all directed neighboring HQs have permitted routes")
  check(sites.get("beaver",0)>5 and sites.get("redneck",0)>5 and sites.get("spacex",0)>5,"all three district styles have multiple sites")
  var start_node=state.logistics.nearest(model.spawn)
  check(state.logistics.reachable(start_node,"").size()==state.logistics.points.size(),"road network is one component")
  check(state.validate().is_empty(),"strategy and fleet invariants")
  if seed_value==42:check_offensive_reserve(state)
 print("DISTRICT_ROUTES failures=",errors," total_ms=",Time.get_ticks_msec()-start)
 quit(errors)

func check_offensive_reserve(state):
 var source
 var destination
 for t in state.territories.values():
  if t.id=="frontier":continue
  for id in state.neighbors(t.id):
   var other=state.territories[id]
   if t.owner==other.owner:continue
   source=t;destination=other
   break
  if source!=null:break
 if source==null:check(false,"hostile neighbor exists");return
 var id="fixture-assault"
 state.operations[id]={"id":id,"source":source.id,"target":destination.id,"faction":source.owner,"status":"Assaulting","soldiers":[],"defenders":[]}
 state.battles.begin(state.operations[id])
 var expected={}
 for i in range(5):
  var record=source.militia[source.militia.size()-1-i]
  record.hp-=2+i
  expected[record.id]=record.hp
 var reserve=state.reinforce(source.id,destination.id,source.owner,5,id)
 check(reserve!="","offensive reserve accepts an actual route from a real donor")
 if reserve=="":return
 var operation=state.operations[reserve]
 for vehicle_id in operation.vehicle_ids:
  var v=state.fleet.vehicles[vehicle_id]
  v.status="Traveling";v.position=v.route[-1];v.index=v.route.size()-1
  for r in operation.soldiers:
   if r.id in v.passengers:r["aboard"]=true
  check(state.fleet.permitted_target(v)==destination.id,"offensive reserve has mission access to its hostile destination")
  state.fleet.advance(1.0)
  if v.status=="Unloading":state.fleet.arrive(v)
 var actual={}
 for record in state.operations[id].soldiers:
  if record.get("rally_until",0.0)>state.time:actual[record.id]=record.hp
 check(actual==expected and operation.status=="Completed","offensive reserves unload existing wounded IDs with rally orders")
 var side=state.battles.battles[id].sides[source.owner]
 check(side.tickets==5,"reserve grants battle tickets after actual unload")
