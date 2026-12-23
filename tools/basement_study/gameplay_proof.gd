extends SceneTree
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
var bad:=0
var checks:=0
var out:=""
func _initialize():run.call_deferred()
func chk(n:bool,s:String):
 print("BASEMENT ",s," => ",n);checks+=1
 if not n:bad+=1
func frames(n:=3):
 for _i in n:await process_frame
func snap(name:String):
 if DisplayServer.get_name()=="headless":return
 await frames(3);await RenderingServer.frame_post_draw;var im:=root.get_texture().get_image();print("EYE ",name, im.save_png(out+"/"+name+".png"))
func finger(id:int,pos:Vector2,down:bool):
 var e:=InputEventScreenTouch.new();e.index=id;e.position=pos;e.pressed=down;root.push_input(e,true)
func drag(id:int,pos:Vector2,del:Vector2):
 var e:=InputEventScreenDrag.new();e.index=id;e.position=pos;e.relative=del;root.push_input(e,true)
func run():
 out=OS.get_cmdline_user_args()[0];var g:=Game.new();root.add_child(g);await process_frame;g.start_level(42,8);g.resume();g.sound.muted=false;g.set_immortal(true)
 g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for i in 7:await physics_frame
 await Tap.tap(g.view.hud.interact);await frames(5);var room=g.home_room
 chk(is_instance_valid(room),"physical outside door opens real home");if room==null:quit(1);return
 var before=g.home_snapshot();room.restore_standing(room.cell_center(room.CELLAR_HATCH),Vector2.DOWN);await frames(6)
 chk(room.field_action_text()=="Спуститься в подвал","native contextual action at actual hatch")
 await snap("01-home-hatch");await Tap.tap(g.view.hud.interact);await frames(3)
 var c=room.cellar
 chk(is_instance_valid(c),"native home HUD tap starts first-person level");if c==null:quit(1);return
 chk(c.bots.size()==2 and not c._los(c.at,c.bots[0].p) and not c._los(c.at,c.bots[1].p),"two physical enemies prestaged out of sight")
 await snap("02-pump-gallery")
 c.paused_input=false
 var initial:Vector2=c.at;finger(7,Vector2(190,340),true);drag(7,Vector2(190,280),Vector2(0,-60))
 for i in 16:await physics_frame
 finger(7,Vector2(190,280),false)
 chk(c.at.distance_to(initial)>.1,"touch stick moves in rendered scene")
 var old_yaw:float=c.yaw;finger(8,Vector2(622,268),true);drag(8,Vector2(586,267),Vector2(-36,-1));finger(8,Vector2(586,267),false)
 chk(absf(c.yaw-old_yaw)>.05,"independent right thumb look")
 # Camera and movement target fixture: same simulation walk and collision path all the way to each encounter.
 c.set_physics_process(false)
 c.yaw=0;c.pitch=-.065;c._camera()
 for i in 130:c.walk(Vector2(0,-1),.023)
 c._camera();chk(c.at.y< -3.2 and c.at.y> -5.7,"first corridor includes open 90-degree turn")
 c.yaw=-PI*.5;c.pitch=-.10;c._camera()
 await snap("03-service-turn")
 for i in 2:
  var bot:Dictionary=c.bots[i]
  var pos:Vector2=bot.p
  if i==1:
   c.yaw=-PI*.5
   for j in 87:c.walk(Vector2(0,-1),.03)
   c.yaw=0
   for j in 48:c.walk(Vector2(0,-1),.03)
   c._camera()
  var diff:Vector3=bot.node.position+Vector3.UP*.37-c.cam.position
  c.yaw=atan2(-diff.x,-diff.z);c.pitch=asin(diff.normalized().y);c._camera()
  chk(c._los(c.at,pos),"turn exposes enemy "+str(i))
  for j in 2:
   c.cooldown=0;await Tap.tap(c.find_child("Pulse",true,false));await frames(2)
   chk(bot.hp==1-j,"native fire button, foe "+str(i)+" hit "+str(j))
   if i==0 and j==0:await snap("04-white-arc")
 chk(c.defeated==2,"two enemies cleared; no respawn")
 # Backtrack around the turn using avatar locomotion; original home node persists.
 c.yaw=PI
 for j in 48:c.walk(Vector2(0,-1),.03)
 c.yaw=PI*.5
 for j in 87:c.walk(Vector2(0,-1),.03)
 c.yaw=PI
 for j in 99:c.walk(Vector2(0,-1),.03)
 c._camera();c._refresh();chk(c.action.visible,"climb button after returning to physical ladder")
 if c.action.visible:await Tap.tap(c.action)
 chk(room.cellar==null and not room.suspended and g.home_room==room and g.mode=="home","same home and HUD restored")
 var after=g.home_snapshot();chk(before.has("interior") and before.interior==after.interior,"house layout unchanged")
 # A second, isolated trial with real enemy contact, not a scripted damage event.
 room.restore_standing(room.cell_center(room.CELLAR_HATCH),Vector2.DOWN);await frames(4)
 await Tap.tap(g.view.hud.interact);await frames(3);var d=room.cellar
 chk(is_instance_valid(d) and d.health==3 and d.defeated==0,"repeat session is local, starts fresh")
 if d:
  d.set_physics_process(false);d.at=d.bots[0].p+Vector2(.94,0);d._camera()
  for i in 220:d._physics_process(.018)
  chk(d.dead and d.health==0 and d.action.visible,"sustained actual contact depletes health, recovery appears")
  await Tap.tap(d.action);chk(room.cellar==null and not room.suspended,"recovery safely returns home")
 print("BASEMENT SUMMARY ",checks," checks, ",bad," failures")
 quit(1 if bad else 0)
