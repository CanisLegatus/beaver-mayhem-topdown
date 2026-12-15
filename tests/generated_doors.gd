extends SceneTree
const Game=preload("res://scripts/game.gd")
const Layout=preload("res://scripts/interiors/layout.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL generated doors: ",what)
func _visual(room,name:String)->void:
 if not OS.get_cmdline_user_args().has("--capture") or DisplayServer.get_name()=="headless":return
 room._place();room.layer.queue_redraw()
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/beaver-"+name+".png")
func _run()->void:
 for kind:String in ["house","tavern","workshop","police","hospital","civil_admin","hq","fort","shop","warehouse"]:
  for seed in range(25):
   var plan:=Layout.generate(seed,"doors:"+kind,kind)
   _check(plan.internal_doors.size()==plan.doors.size()-1,"leaf in every indoor gap")
   for d:Dictionary in plan.internal_doors:
    var cell:Vector2i=d.cell
    var a:Vector2i=cell-d.normal
    var b:Vector2i=cell+d.normal
    _check(cell!=plan.entry and plan.floors[a.y*plan.width+a.x]!="" and plan.floors[b.y*plan.width+b.x]!="","door connects distinct spaces, not a wall/exterior")
 root.size=Vector2i(1050,590)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var site:Dictionary={}
 for row:Dictionary in game.building_portals.by_id.values():
  if row.kind!="house":continue
  game.level.stream_at(row.door,true)
  site=game.building_portals.resolve(game.level,row.id)
  if not site.is_empty():break
 _check(not site.is_empty(),"usable generated facade")
 if site.is_empty():quit(1);return
 game.player.position=site.approach
 game.level.stream_at(game.player.position,true)
 game.external_action_age=0.0
 game.enter_building()
 await physics_frame;await process_frame
 _check(game.mode=="building" and game.separated!=null,"real action opened generated room")
 if game.separated==null:quit(1);return
 var room=game.separated
 room.set_physics_process(false)
 for door:Dictionary in room.door_leaves:
  var n:Vector2=door.normal
  var mid:Vector2=door.mid
  var near:=mid-n*21
  var far:=mid+n*36
  room.avatar=near
  _check(not room._clear(mid) and room._clear(near),"shut door stops body but adjacent floor remains walkable")
  _check(room._nearest().get("title","")=="Открыть дверь","contextual door shown")
  _check(room.field_action_text()=="Открыть дверь","shared field action reflects same leaf")
  await _visual(room,"generated-door-closed")
  game.interact()
  _check(Vector2(door.closed).rotated(float(door.goal)).dot(n)>0,"contextual opening swings away")
  for i in range(20):room._physics_process(1.0/60.0)
  _check(room._clear(mid) and absf(door.angle)>1.4,"open passage has no center collision")
  await _visual(room,"generated-door-open")
  var touch:=InputEventScreenTouch.new()
  touch.index=3;touch.pressed=true;touch.position=Vector2(70,490)
  game._input(touch)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=touch.position+n*65.0
  game._input(drag)
  _check(game.controls.left_id==3 and Vector2(game.controls.movement).dot(n)>.95,"global indoor HUD receives touch movement")
  for i in range(120):
   room._physics_process(1.0/60.0)
   if (Vector2(room.avatar)-mid).dot(n)>24:break
  _check((Vector2(room.avatar)-mid).dot(n)>24,"touch stick crosses real leaf without clipping")
  touch.pressed=false;game._input(touch)
  room.clear_controls()
  room.avatar=Vector2(-150,-150)
  room.door_occupants.append(mid)
  room._advance_doors(1.0,Vector2.ZERO)
  _check(absf(door.angle)>1.4,"a follower occupying the threshold holds leaf open")
  room.door_occupants.clear()
  room._advance_doors(1.0,Vector2.ZERO)
  _check(absf(door.angle)<.01,"empty door auto-closes")
  room.avatar=far
  room._place()
  var tap:=InputEventMouseButton.new()
  tap.pressed=true;tap.button_index=MOUSE_BUTTON_LEFT
  tap.position=room.frame_origin+(mid-n*36.0)*room.frame_scale
  room._gui_input(tap)
  for i in range(100):
   room._physics_process(1.0/60.0)
   if (Vector2(room.avatar)-mid).dot(n)<-13:break
  _check((Vector2(room.avatar)-mid).dot(n)<-13 and Vector2(door.closed).rotated(float(door.goal)).dot(n)<0,"tap-walk crosses opposite way and leaf swings the other direction")
  room.clear_controls()
  door.goal=0.0;door.held=0.0;door.angle=0.0
 game._close_separate()
 game.queue_free();await process_frame
 print("Generated doors: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
