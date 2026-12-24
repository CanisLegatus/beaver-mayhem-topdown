extends SceneTree
const Layout=preload("res://scripts/basement/maze_layout.gd")
const Sump=preload("res://scripts/basement/sump.gd")
const Rail=preload("res://scripts/basement/rail_passage.gd")
var fail:=0
func check(ok:bool,msg:String):
 if not ok:push_error(msg);fail+=1
func _initialize():call_deferred("run")
func run():
 var ranges:=[[99999,0],[99999,0],[99999,0],[99999,0]];var sig:={}
 for seed_ in range(1,129):
  var d=Layout.generate(seed_);var f:Dictionary=d.dist;var end:=Vector2i(d.end/4.)
  check(f.size()==d.cells.size(),"unreachable %d"%seed_)
  var branches:=0;var tips:=0;var edges:=0
  for c:Vector2i in f:
   var deg:=0
   for dir:Vector2i in Layout.SIDES:
    if f.has(c+dir) and Layout.linked(c,c+dir,d.gates):deg+=1
   edges+=deg
   if c.x not in [5,6]:
    if deg>=3:branches+=1
    if deg==1:tips+=1
  var values:=[branches,tips,edges/2-f.size()+1,f[end]]
  for n in values.size():ranges[n]=[mini(ranges[n][0],values[n]),maxi(ranges[n][1],values[n])]
  check(branches>=8 and tips>=2 and edges/2-f.size()+1>=6 and f[end]>=18,"weak graph %d"%seed_)
  check(d.cross_y!=d.west_y and d.west_y!=d.east_y and d.cross_y!=d.east_y,"rail itinerary")
  sig[hash(d.cells)]=true
 print("128 seeds | junctions (wings only), dead ends (wings), cycles, reward distance in 4m tiles: ",ranges," fingerprints ",sig.size())
 if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=false
 var s=Sump.new();s.setup(true,17);root.add_child(s);s._descend()
 for i in 2000:
  if not s.lift_mode:break
  await physics_frame
 check(not s.lift_mode and s.maze_ready,"native lift entry")
 if s.lift_mode:quit(1);return
 var rd=Layout.generate(17);var rail_y:float=rd.cross_y*4.
 check(s._clear(Vector2(18.,rail_y),.24) and s._clear(Vector2(26.,rail_y),.24),"cross reachable")
 check(s._clear(Vector2(22.,rail_y),.24),"rail collision cannot walk")
 for b:Dictionary in s.bots:b.hp=0
 var g=DisplayServer.get_name()!="headless";var folder:=OS.get_environment("BM_MAZE_PROOF")
 if g:
  s.at=Vector2(16.4,rail_y+.45);s.yaw=-PI*.5;s.pitch=-.02;s._camera()
  await shot(folder+"/01-crossing.jpg")
 s.at=Vector2(24.99,rail_y);s.yaw=0.;s.pitch=0.;s._camera()
 var seen_far:=false;var previous:=INF;var pop:=false;var close:=false
 for i in 3800:
  await physics_frame
  var t=s.rails.train
  if not is_instance_valid(t) or not t.visible:continue
  var dist:float=t.position.z-rail_y
  if previous==INF:pop=absf(dist)<75.
  else:check(absf(t.position.z-previous)<(4.5 if g else 1.1),"train jumped")
  previous=t.position.z
  if dist< -82.:seen_far=true
  if dist> -72. and dist< -66. and g and not close:
   await shot(folder+"/02-approach.jpg");close=true
  if dist> -53. and dist< -48.:
   check(not s.dead,"shoulder is safe");s.at=Vector2(22.,rail_y);break
 check(not pop and seen_far,"train appeared nearby")
 for i in 180:
  await physics_frame
  if s.dead:break
 check(s.dead and s.health==0 and s.rails.deaths==1,"swept train impact")
 if s.dead:
  var start:Vector3=s.rails.head.position
  for i in 12:await physics_frame
  if g:
   await shot(folder+"/03-impact.jpg")
  check(s.rails.head.position.distance_to(start)>1. and s.crash_tint.color.a>.1,"impact motion / tint")
  for i in 150:await physics_frame
  check(s.field_action_text()=="Домой" and s.rails.deaths==1,"home action / double death")
 print("Lift -> crossing -> safe shoulder -> far train -> lethal contact -> physical displacement -> return, failures ",fail)
 quit(1 if fail else 0)

func shot(path:String):
 RenderingServer.render_loop_enabled=true
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(path,.90)
 RenderingServer.render_loop_enabled=false
