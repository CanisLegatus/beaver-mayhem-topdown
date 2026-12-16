extends SceneTree
## The normal streamed chunk and building CanvasItem callbacks must run.
## Headless draw validation, not a rendered screenshot or Android proof.
const Game=preload("res://scripts/game.gd")
var g
var checks:=0
var failures:=0
var longest_step:=0.

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL district stream: ",label)

func frames(n:int)->void:
 for i in n:await process_frame

func _walk_site(site:Dictionary)->bool:
 # Spawn the independent local fixture at its mapped road join. We then
 # traverse the approach via the actual joystick/player collision, no
 # coordinate assignments or warps between join and the entrance.
 g.player.position=site.road_join
 g.player.velocity=Vector2.ZERO
 g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(15)
 var start:=Vector2(88.,463.)
 var press:=InputEventScreenTouch.new()
 press.index=9;press.position=start;press.pressed=true
 root.push_input(press,true)
 for i in 210:
  var last:Vector2=g.player.position
  if last.distance_to(site.approach)<7.:break
  var event:=InputEventScreenDrag.new()
  event.index=9;event.position=start+last.direction_to(site.approach)*minf(53.,last.distance_to(site.approach)*6.)
  root.push_input(event,true)
  await physics_frame
  longest_step=maxf(longest_step,g.player.position.distance_to(last))
 var release:=InputEventScreenTouch.new()
 release.index=9;release.position=start;release.pressed=false
 root.push_input(release,true)
 await frames(16)
 return g.player.position.distance_to(site.approach)<10.

func _run()->void:
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g)
 await process_frame
 g.start_level(42,9)
 g.resume()
 g.sound.muted=true
 g.set_immortal(true)
 var m=g.level.model
 var pilot:Dictionary=m.district_pilot
 if pilot.is_empty():check(false,"complete seed42 pilot");quit(1);return
 check(m.generation==9,"test runs actual game with opted-in world")
 var visits:=[["plaza",pilot.plaza],["shop",pilot.shop],["home",pilot.home],["hospital",pilot.hospital]]
 var seen_categories:={}
 for plan:Dictionary in m.district_plans.values():
  if not plan.has("role_street"):continue
  var site:Dictionary=plan.parcels[0]
  var group:="atlas_open" if site.building_kind=="" else "atlas_shell"
  if seen_categories.has(group):continue
  seen_categories[group]=true
  visits.append([group+" "+str(plan.template_id),site])
 check(seen_categories.size()==2,"candidate has new open geometry and accessible shells")
 for row:Array in visits:
  var k:String=row[0]
  var parcel:Dictionary=row[1]
  check(await _walk_site(parcel),k+" approch is physically traversable")
  var chunk=g.level.loaded.get(parcel.cell)
  check(is_instance_valid(chunk) and chunk.build_complete,"actual instantiated stream chunk "+k)
  if not is_instance_valid(chunk):continue
  chunk.queue_redraw()
  RenderingServer.force_draw()
  if parcel.has("portal_id"):
   var found:=false
   for node in chunk.get_children():
    var data:Variant=node.get("data")
    if not data is Dictionary or data.get("id","")!=parcel.portal_id:continue
    found=true;node.queue_redraw()
    if is_instance_valid(node.get("roof")):node.roof.queue_redraw()
    if is_instance_valid(node.get("oriented_art")):node.oriented_art.queue_redraw()
    RenderingServer.force_draw()
   check(found,"real exterior building node "+k)
  await frames(8)
 check(longest_step<=5.,"no displacement jumps along local approaches")
 print("District streamed walk/draw: %d/%d, max physics move %.3f."%[checks-failures,checks,longest_step])
 g.queue_free();await frames(3)
 quit(1 if failures else 0)
