extends SceneTree
# Native city track. Execute with -- --world-30x-metropolis.
const Game=preload("res://scripts/game.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const SITE=preload("res://scripts/world/metropolis_parking.gd")
var errors:=0
var checks:=0
var g
func check(ok:bool,label:String):
 checks+=1
 if not ok:errors+=1;printerr("FAIL parking ",label)
func _initialize():run.call_deferred()

func clear_asphalt(m,box:Rect2)->bool:
 var cell:=Vector2i((box.get_center()/800.).floor())
 for edge:Dictionary in m.country.nearby_segments(cell):
  if District.collision_with_route(box,edge,float(edge.width)*.5):return false
 return true

func nudge(at:Vector2):
 g.player.position=at;g.player.velocity=Vector2.ZERO
 g.level.stream_at(at,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.strategy.update_transport()
 for i in 12:await physics_frame

func parked(slot:int)->Dictionary:
 for v:Dictionary in g.strategy.state.fleet.vehicles.values():
  if v.home==SITE.ZONE and v.slot==slot:return v
 return {}

func body_box(v:Dictionary)->Rect2:
 var node=g.strategy.vehicle_nodes.get(v.id)
 if not is_instance_valid(node):return Rect2()
 var h:Vector2=node.shape_node.shape.size*.5
 var t:Transform2D=node.global_transform
 return Rect2(t*(-h),Vector2.ZERO).expand(t*Vector2(h.x,-h.y)).expand(t*h).expand(t*Vector2(-h.x,h.y))

func shot(name:String):
 var output:=OS.get_environment("BEAVER_SCREEN_DIR")
 if output.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"native frame "+name)

func run():
 root.size=Vector2i(1280,800)
 g=Game.new();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null:quit(1);return
 var m=g.level.model;var s=g.strategy.state
 var hq:Dictionary=s.territories[SITE.ZONE]
 var site:Dictionary=s.civic_sites[SITE.ZONE].police
 var city:bool="--world-30x-metropolis" in OS.get_cmdline_user_args()
 if not city:
  check(hq.base.parking==Rect2(102890.,102915.,290.,270.) and site.parking.size==Vector2(72.,58.),"old worlds retain their original yard geometry")
  print("METROPOLIS_PARKING_LEGACY checks=",checks," errors=",errors)
  quit(1 if errors else 0);return
 g.resume()
 await nudge(Vector2(103080,103000))
 check(hq.base.parking==SITE.YARD and clear_asphalt(m,hq.base.parking.grow(3.)),"full paved yard and borders are outside driving lanes")
 check(hq.base.entrance==Vector2(102595.,103045.) and not g.level.blocked(hq.base.entrance,18.),"HQ pedestrian doorway unchanged and accessible")
 check(g.line_clear(site.approach,site.road_entry),"separate police pedestrian frontage still accessible")
 var v0:=parked(0);var v1:=parked(1);var v2:=parked(2)
 if v0.is_empty() or v1.is_empty() or v2.is_empty():quit(2);return
 var boxes:Array[Rect2]=[]
 for v in [v0,v1,v2]:
  var body:=body_box(v)
  var bay:Rect2=site.parking if v.has("station") else hq.base.parking
  check(body.has_area() and bay.encloses(body) and clear_asphalt(m,body.grow(3.)),str(v.id)+" physical truck box inside bay, clear of asphalt")
  check(g.level.blocked(body.get_center(),1.) and not g.level.blocked(Vector2(body.get_center().x,102860.),14.),"actual collision in bay only; through lane open")
  for old:Rect2 in boxes:check(not body.intersects(old),"adjacent parked trucks do not overlap")
  boxes.append(body)
 check(v2.get("station","")==SITE.ZONE and site.vehicle_access[-1]==SITE.MERGE,"patrol bay still belongs to original station and has real road join")
 await shot("yard-and-lanes")
 await nudge(Vector2(102790.,102738.))
 await shot("police-recess")
 await nudge(Vector2(104820.,102820.))
 check(not g.level.blocked(g.player.position,17.),"pilot at requested east scene has walkable crossing")
 await shot("east-pilot")
 await nudge(Vector2(103080.,103000.))
 # Real dispatch/return without using a criminal fixture or moving the truck
 # directly. Hold strategy bookkeeping steady, pump the actual vehicle solver.
 g.strategy.set_physics_process(false)
 g.strategy.set_process(false)
 var node=g.strategy.vehicle_nodes[v0.id]
 var home:Vector2=v0.position
 var target:=Vector2(103350.,102850.)
 var itinerary:PackedVector2Array=s.logistics.route(hq.base.road_entry,target,v0.faction,SITE.ZONE,SITE.ZONE)
 check(not itinerary.is_empty(),"through route connects new apron to the native road graph")
 s.fleet.assign(v0,"parking-proof",itinerary)
 check(v0.route[0]==home and hq.base.road_entry in v0.route,"departure uses the actual apron, not a lane spawn")
 v0.status="Traveling";v0.wait=0.;v0.index=1
 var moved:=0.;var prev:Vector2=node.position;var moved_at_join:=false
 for i in 480:
  await physics_frame
  moved=maxf(moved,prev.distance_to(node.position));prev=node.position
  moved_at_join=moved_at_join or absf(node.position.y-102850.)<45.
  if node.position.distance_to(target)<48.:break
 check(moved_at_join and node.position.distance_to(target)<48. and moved<10.,"truck turned onto the lane with continuous physical movement")
 s.fleet.return_home(v0)
 check(v0.status=="Returning" and Vector2(v0.route[-1])==home,"return route terminates at the same real bay")
 for i in 620:
  await physics_frame
  moved=maxf(moved,prev.distance_to(node.position));prev=node.position
  if v0.status=="Parked":break
 await physics_frame
 moved=maxf(moved,prev.distance_to(node.position))
 check(v0.status=="Parked" and node.position.distance_to(home)<1.5 and v0.position==home and moved<10.,"truck physically settles in its bay without a final snap")
 print("METROPOLIS_PARKING checks=",checks," errors=",errors," travel_max_step=",moved," truck_at=",node.position)
 g.queue_free();await process_frame
 quit(1 if errors else 0)
